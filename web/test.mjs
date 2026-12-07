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

// Commands contain the values unquoted (all values are shell-safe by the rules above).
const cmd = C.txCommand('Commit', ['namteco', '1', vector.commitments[0].commitment]);
ok(cmd.includes('-func Commit') && cmd.includes('-args namteco') && cmd.includes(vector.commitments[0].commitment), 'commit command');

console.log(`${passed} passed, ${failed} failed`);
process.exit(failed ? 1 : 0);
