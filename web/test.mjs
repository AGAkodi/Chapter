// Run: node web/test.mjs (Node 20+). Checks the helper's hashing against
// docs/test-vector.json, and that the Gno tests use the same vectors, so the
// browser and the realm agree byte for byte.
import { createRequire } from 'node:module';
import { readFileSync } from 'node:fs';
import { fileURLToPath } from 'node:url';
import { dirname, join } from 'node:path';

const here = dirname(fileURLToPath(import.meta.url));
const require = createRequire(import.meta.url);
const C = require(join(here, 'chapter.js'));
const vector = JSON.parse(readFileSync(join(here, '..', 'docs', 'test-vector.json'), 'utf8'));
const gnoCommitTest = readFileSync(join(here, '..', 'p', 'electionlogic', 'commitment_test.gno'), 'utf8');
const gnoRollTest = readFileSync(join(here, '..', 'p', 'electionlogic', 'roll_test.gno'), 'utf8');

let failed = 0;
let passed = 0;
function ok(cond, msg) {
  if (cond) { passed++; } else { failed++; console.error('FAIL: ' + msg); }
}

for (const [i, v] of vector.commitments.entries()) {
  ok(C.canonical(v.org, v.election, v.voter, v.candidate, v.salt) === v.canonical, `canonical ${i}`);
  const h = await C.commitment(v.org, v.election, v.voter, v.candidate, v.salt);
  ok(h === v.commitment, `commitment ${i}: got ${h}, want ${v.commitment}`);
  ok(gnoCommitTest.includes(v.commitment), `Gno test file is missing commitment ${i}`);
}
for (const [i, r] of vector.rolls.entries()) {
  const h = await C.rollHash(r.addresses);
  ok(h === r.hash, `roll ${i}: got ${h}, want ${r.hash}`);
  ok(gnoRollTest.includes(r.hash), `Gno test file is missing roll hash ${i}`);
}

// Address check: same cases as gnovm/stdlibs/chain/address_test.gno.
ok(C.isAddress('g1jg8mtutu9khhfwc4nxmuhcpftf0pajdhfvsqf5'), 'valid address');
ok(C.isAddress('g1f4v282mwyhu29afke4vq5r2xzcm6z3ftnugcnv'), 'valid address 2');
ok(!C.isAddress('g1jg8mtutu9khhfwc4nxmuhcpftf0pajdhfvsqf1'), 'bad char 1');
ok(!C.isAddress('g1jg8mtutu9khhfwc4nxmuhcpftf0pajdhfvsqfb'), 'bad char b');
ok(!C.isAddress('g1jg8mtutu9khhfwc4nxmuhcpftf0pajdhfvsqf4'), 'bad checksum');
ok(!C.isAddress('g1u0000000000000000000000000000000000000'), 'zero address');
ok(!C.isAddress(''), 'empty');

// Salt rules match electionlogic.ValidateSalt.
for (let i = 0; i < 50; i++) {
  const s = C.newSalt(20);
  ok(s.length === 20 && C.saltError(s) === '', `new salt valid: ${s}`);
}
ok(C.saltError('abcdefghijklmno') !== '', 'salt 15 too short');
ok(C.saltError('abcdefghijklmnop') === '', 'salt 16 ok');
ok(C.saltError('abcdefghijklmno|') !== '', 'salt with |');
ok(C.slugError('namteco') === '' && C.slugError('Bad') !== '', 'slug rules');
ok(C.electionIDError('1') === '' && C.electionIDError('01') !== '' && C.electionIDError('0') !== '', 'election id rules');

// Pasted candidate list.
const pasted = '| `g1jg8mtutu9khhfwc4nxmuhcpftf0pajdhfvsqf5` | statement | yes |\n| `g1f4v282mwyhu29afke4vq5r2xzcm6z3ftnugcnv` | x | no |';
ok(C.findAddresses(pasted).length === 2, 'find addresses in pasted table');

// Candidate list from the realm's vote link. This query string is copied
// from the render_phases filetest golden output, so the realm's encoder and
// this parser are checked against each other.
const link = '?org=namteco&e=1&c=g1v9jxzh6lta047h6lta047h6lta047h6l6e3au6%3AAda%20%2AObi%2A%20%7C%20chair%20%26%20treasurer&c=g1vfjkuh6lta047h6lta047h6lta047h6lqmsqmg%3ABen%20Eze';
const cands = C.parseCandidates(link);
ok(cands.length === 2, 'two candidates from link');
ok(cands[0].address === 'g1v9jxzh6lta047h6lta047h6lta047h6l6e3au6' && cands[0].name === 'Ada *Obi* | chair & treasurer', 'name with symbols decoded');
ok(cands[1].name === 'Ben Eze', 'second name');
ok(C.parseCandidates('?c=g1nope%3AX&c=' + cands[1].address + '%3A&c=' + cands[1].address).length === 0, 'bad address, empty name and missing colon skipped');
ok(C.parseCandidates('?c=' + cands[1].address + '%3AA&c=' + cands[1].address + '%3AB').length === 1, 'repeated address kept once');
ok(C.parseCandidates('?c=' + cands[1].address + '%3A' + 'x'.repeat(65)).length === 0, 'name over 64 skipped');
ok(C.parseCandidates('').length === 0, 'no list');

// Network and realm from the vote link: only listed realms are accepted.
const before = JSON.stringify(C.CONFIG);
ok(C.useLinkNetwork('?net=gnoland-1&r=gno.land/r/g1attacker000000000000000000000000000000/chapter') !== '' && JSON.stringify(C.CONFIG) === before, 'unknown realm refused, config unchanged');
ok(C.useLinkNetwork('?net=nope-1&r=' + C.CONFIG.realmPath) !== '', 'unknown network refused');
ok(C.useLinkNetwork('?org=x') === '' && JSON.stringify(C.CONFIG) === before, 'no network in link keeps defaults');
ok(C.useLinkNetwork('?net=gnoland-1&r=gno.land%2Fr%2Fg1knxnvg0h96mzt62n3j75tmja2gx0njj04ua4mp%2Fchapter') === '' && C.CONFIG.chainId === 'gnoland-1' && C.CONFIG.remote === 'https://rpc.gno.land:443', 'mainnet link switches network');
Object.assign(C.CONFIG, JSON.parse(before));

// The printed gnokey command must have room for Reveal, the costliest
// voter call (about 12.1M gas measured on gnodev).
ok(Number(C.CONFIG.gasWanted) >= 15000000, 'gnokey command gas covers Reveal');
ok(Number(C.CONFIG.gasFee.replace('ugnot', '')) * 1000 >= Number(C.CONFIG.gasWanted), 'gas fee meets 1 ugnot per 1000 gas');

// Commands contain the values unquoted (all values are shell-safe by the rules above).
const cmd = C.txCommand('Commit', ['namteco', '1', vector.commitments[0].commitment]);
ok(cmd.includes('-func Commit') && cmd.includes('-args namteco') && cmd.includes(vector.commitments[0].commitment), 'commit command');

// Adena request: one /vm.m_call with the fields of gno-js-client's MsgCall,
// no gas fields (TransactionParams in onbloc/adena-wallet has none).
globalThis.Chapter = C;
const W = require(join(here, 'wallet.js'));
const voter = 'g1jg8mtutu9khhfwc4nxmuhcpftf0pajdhfvsqf5';
const req = W.buildCallRequest(voter, 'Commit', ['namteco', 1, vector.commitments[0].commitment]);
const msg = req.messages[0];
ok(req.messages.length === 1 && msg.type === '/vm.m_call', 'adena message type');
ok(JSON.stringify(Object.keys(msg.value)) === JSON.stringify(['caller', 'send', 'max_deposit', 'pkg_path', 'func', 'args']), 'adena MsgCall fields');
ok(msg.value.caller === voter && msg.value.pkg_path === C.CONFIG.realmPath && msg.value.func === 'Commit', 'adena caller, path, func');
ok(msg.value.args.every((a) => typeof a === 'string') && msg.value.args[1] === '1', 'adena args are strings');
ok(msg.value.send === '' && msg.value.max_deposit === '', 'adena sends no coins');
ok(req.networkInfo.chainId === C.CONFIG.chainId && req.networkInfo.rpcUrl === C.CONFIG.remote, 'adena network info');
ok(!('gasFee' in req) && !('gasWanted' in req), 'adena request has no gas fields');

// Adena responses in plain words.
const success = W.describeResult({ status: 'success', type: 'TRANSACTION_SUCCESS', data: { hash: 'abc=', height: '12' } });
ok(success.ok && success.text.includes('abc=') && success.text.includes('12'), 'adena success');
ok(!W.describeResult({ status: 'failure', type: 'TRANSACTION_REJECTED' }).ok, 'adena rejected');
const refused = W.describeResult({ status: 'failure', type: 'TRANSACTION_FAILED', message: 'failed', data: { log: '--= Error =--\nData: voting is not open\n0 errors.go:103 - VM panic: voting is not open\n' } });
ok(!refused.ok && refused.text === 'The realm refused it: voting is not open.', `adena realm panic: ${refused.text}`);
ok(W.describeResult({ type: 'WALLET_LOCKED' }).text.includes('locked'), 'adena locked');
ok(W.describeResult({ type: 'SOMETHING_NEW', message: 'odd' }).text.includes('odd'), 'adena unknown type');
ok(W.shortAddress(voter) === 'g1jg8mtu...fvsqf5', 'short address');

console.log(`${passed} passed, ${failed} failed`);
process.exit(failed ? 1 : 0);
