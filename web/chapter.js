// Chapter ballot helper logic. No network calls, no storage.
// Works in browsers and in Node 20+ (globalThis.crypto.subtle).
(function (root) {
  'use strict';

  // Set at deploy time by scripts/redeploy.sh. Values here are for the
  // Onyx testnet and must be checked again on deploy day.
  var CONFIG = {
    realmPath: 'gno.land/r/g1knxnvg0h96mzt62n3j75tmja2gx0njj04ua4mp/chapter/v2',
    chainId: 'onyx-1',
    chainName: 'Gno.land Onyx testnet',
    remote: 'https://rpc.onyx.testnets.gno.land:443',
    gnoweb: 'https://onyx.testnets.gno.land',
    // Measured: Commit about 10.1M gas, Reveal about 12.1M. 20M leaves room.
    gasFee: '20000ugnot',
    gasWanted: '20000000',
  };

  // Networks and the Chapter realms the helper will send votes to. A vote
  // link names its network and realm; anything not listed here is refused,
  // so a crafted link cannot point votes at a look-alike realm.
  var NETWORKS = {
    'onyx-1': {
      chainName: 'Gno.land Onyx testnet',
      remote: 'https://rpc.onyx.testnets.gno.land:443',
      gnoweb: 'https://onyx.testnets.gno.land',
      realms: [
        'gno.land/r/g1knxnvg0h96mzt62n3j75tmja2gx0njj04ua4mp/chapter',
        'gno.land/r/g1knxnvg0h96mzt62n3j75tmja2gx0njj04ua4mp/chapter/v2',
        'gno.land/r/g1knxnvg0h96mzt62n3j75tmja2gx0njj04ua4mp/chapter/v3',
      ],
    },
    'gnoland-1': {
      chainName: 'Gno.land',
      remote: 'https://rpc.gno.land:443',
      gnoweb: 'https://gno.land',
      realms: ['gno.land/r/g1knxnvg0h96mzt62n3j75tmja2gx0njj04ua4mp/chapter'],
    },
  };

  // useLinkNetwork switches CONFIG to the network and realm named by a vote
  // link (?net=..&r=..). It returns an error message, or '' when the link
  // names none or a known one.
  function useLinkNetwork(search) {
    var p = new URLSearchParams(search || '');
    var net = p.get('net');
    var realm = p.get('r');
    if (!net && !realm) return '';
    var n = Object.prototype.hasOwnProperty.call(NETWORKS, net || '') ? NETWORKS[net] : null;
    if (!n || n.realms.indexOf(realm) < 0) {
      return 'This vote link names a network or realm the helper does not know. Open it again from the election page.';
    }
    CONFIG.chainId = net;
    CONFIG.chainName = n.chainName;
    CONFIG.remote = n.remote;
    CONFIG.gnoweb = n.gnoweb;
    CONFIG.realmPath = realm;
    return '';
  }

  var VERSION = 'chapter/v1';
  var SALT_ALPHABET = 'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789';

  function canonical(org, electionID, voter, candidate, salt) {
    return [VERSION, org, electionID, voter, candidate, salt].join('|');
  }

  function toHex(buf) {
    var bytes = new Uint8Array(buf);
    var out = '';
    for (var i = 0; i < bytes.length; i++) {
      out += (bytes[i] < 16 ? '0' : '') + bytes[i].toString(16);
    }
    return out;
  }

  function sha256Hex(text) {
    var data = new TextEncoder().encode(text);
    return root.crypto.subtle.digest('SHA-256', data).then(toHex);
  }

  function commitment(org, electionID, voter, candidate, salt) {
    return sha256Hex(canonical(org, electionID, voter, candidate, salt));
  }

  function rollHash(sortedAddresses) {
    return sha256Hex('chapter/roll/v1\n' + sortedAddresses.join('\n'));
  }

  // 20 characters from 62 symbols, about 119 bits. Rejection sampling keeps
  // every symbol equally likely.
  function newSalt(length) {
    length = length || 20;
    var out = '';
    var buf = new Uint8Array(1);
    while (out.length < length) {
      root.crypto.getRandomValues(buf);
      if (buf[0] < 248) { // 248 = 4 * 62
        out += SALT_ALPHABET[buf[0] % 62];
      }
    }
    return out;
  }

  // Same rules as electionlogic.ValidateSalt.
  function saltError(salt) {
    if (salt.length < 16) return 'The salt must be at least 16 characters.';
    if (salt.length > 128) return 'The salt must be at most 128 characters.';
    if (!/^[A-Za-z0-9_-]+$/.test(salt)) return 'The salt may only use letters, digits, - and _.';
    return '';
  }

  function slugError(s) {
    if (!/^[a-z0-9-]{3,32}$/.test(s)) return 'The organisation slug uses 3 to 32 lowercase letters, digits or -.';
    return '';
  }

  function electionIDError(s) {
    if (!/^[1-9][0-9]{0,18}$/.test(s)) return 'The election number is a whole number like 1 or 2.';
    return '';
  }

  // Bech32 checksum check (BIP-173) for g1 addresses.
  var CHARSET = 'qpzry9x8gf2tvdw0s3jn54khce6mua7l';
  function polymod(values) {
    var GEN = [0x3b6a57b2, 0x26508e6d, 0x1ea119fa, 0x3d4233dd, 0x2a1462b3];
    var chk = 1;
    for (var i = 0; i < values.length; i++) {
      var top = chk >>> 25;
      chk = ((chk & 0x1ffffff) << 5) ^ values[i];
      for (var j = 0; j < 5; j++) {
        if ((top >>> j) & 1) chk ^= GEN[j];
      }
    }
    return chk >>> 0;
  }
  function isAddress(addr) {
    if (typeof addr !== 'string' || addr.length !== 40 || addr.slice(0, 2) !== 'g1') return false;
    var data = [];
    for (var i = 2; i < addr.length; i++) {
      var v = CHARSET.indexOf(addr[i]);
      if (v < 0) return false;
      data.push(v);
    }
    // hrp "g" expanded: [high bits of 'g'], 0, [low bits of 'g']
    var hrp = [3, 0, 7];
    return polymod(hrp.concat(data)) === 1;
  }

  function addressError(addr, label) {
    if (!isAddress(addr)) return label + ' does not look like a Gno address. It starts with g1 and is 40 characters long.';
    return '';
  }

  function txCommand(func, args, keyName) {
    var parts = ['gnokey maketx call', '-pkgpath ' + CONFIG.realmPath, '-func ' + func];
    for (var i = 0; i < args.length; i++) parts.push('-args ' + args[i]);
    parts.push('-gas-fee ' + CONFIG.gasFee, '-gas-wanted ' + CONFIG.gasWanted,
      '-chainid ' + CONFIG.chainId, '-remote ' + CONFIG.remote, keyName || 'mykey');
    return parts.join(' \\\n  ');
  }

  // Pull every g1 address out of pasted text (for example the Candidates
  // table copied from the election page).
  function findAddresses(text) {
    var found = (text || '').match(/g1[0-9a-z]{38}/g) || [];
    var seen = {};
    return found.filter(function (a) {
      if (seen[a] || !isAddress(a)) return false;
      seen[a] = true;
      return true;
    });
  }

  // parseCandidates reads the candidate list from the helper link built by
  // the realm: one "c" value per candidate, "<address>:<name>". Bad or
  // repeated entries are skipped, so a damaged link shows fewer names
  // rather than a wrong one.
  function parseCandidates(search) {
    var params = new URLSearchParams(search || '');
    var out = [];
    var seen = {};
    params.getAll('c').forEach(function (raw) {
      var i = raw.indexOf(':');
      if (i < 0) return;
      var addr = raw.slice(0, i);
      var name = raw.slice(i + 1).trim();
      if (!isAddress(addr) || !name || Array.from(name).length > 64 || seen[addr]) return;
      seen[addr] = true;
      out.push({ address: addr, name: name });
    });
    return out;
  }

  // ---- Organiser page ----

  var HELPER_URL = 'https://agakodi.github.io/Chapter/helper.html';
  var MAX_ADDRESSES_PER_CALL = 100; // r/chapter MaxAddressesPerCall

  // Same rules as electionlogic.ValidateTimetable, with the same order, so the
  // page refuses what the realm would refuse before the wallet is opened.
  // Times are unix seconds.
  function timetableError(tt, now) {
    if (!(tt.nomStart > now)) return 'Nomination must start in the future.';
    if (!(tt.nomEnd > tt.nomStart)) return 'Nomination must end after it starts.';
    if (!(tt.voteStart >= tt.nomEnd)) return 'Voting cannot start before nomination ends.';
    if (!(tt.voteEnd > tt.voteStart)) return 'Voting must end after it starts.';
    if (!(tt.revealEnd > tt.voteEnd)) return 'The reveal window must end after voting ends.';
    return '';
  }

  // Same rule as electionlogic.ValidateText with MaxNameLen 64.
  function nameError(name, label) {
    var n = Array.from(name).length;
    if (n === 0) return label + ' cannot be empty.';
    if (n > 64) return label + ' can be at most 64 characters.';
    if (/[\r\n]/.test(name)) return label + ' must be on one line.';
    return '';
  }

  // voterList reads every g1 address from pasted text. The officer's own
  // address is left out and reported, because the realm refuses it.
  function voterList(text, officer) {
    var all = findAddresses(text);
    var out = all.filter(function (a) { return a !== officer; });
    return { addresses: out, officerRemoved: out.length !== all.length };
  }

  function batches(list, size) {
    size = size || MAX_ADDRESSES_PER_CALL;
    var out = [];
    for (var i = 0; i < list.length; i += size) out.push(list.slice(i, i + size));
    return out;
  }

  // queryEscape matches the realm's queryEscape byte for byte: everything
  // outside A-Z a-z 0-9 - _ . ~ is percent-encoded with upper-case hex.
  function queryEscape(s) {
    var bytes = new TextEncoder().encode(s);
    var out = '';
    for (var i = 0; i < bytes.length; i++) {
      var c = bytes[i];
      var ch = String.fromCharCode(c);
      if (/[A-Za-z0-9._~-]/.test(ch)) out += ch;
      else out += '%' + (c < 16 ? '0' : '') + c.toString(16).toUpperCase();
    }
    return out;
  }

  // shareLinks returns the election page on gnoweb (it always shows the
  // candidates stored on chain and, during voting, the vote link) and a
  // direct ballot link built the same way the realm builds it.
  function shareLinks(org, electionID, candidates) {
    var page = CONFIG.gnoweb + CONFIG.realmPath.replace(/^gno\.land/, '') + ':org/' + org + '/e/' + electionID;
    var q = '?net=' + queryEscape(CONFIG.chainId) + '&r=' + queryEscape(CONFIG.realmPath) +
      '&org=' + queryEscape(org) + '&e=' + queryEscape(String(electionID));
    candidates.slice().sort(function (a, b) { return a.address < b.address ? -1 : a.address > b.address ? 1 : 0; })
      .forEach(function (c) { q += '&c=' + queryEscape(c.address + ':' + c.name); });
    return { electionPage: page, ballot: HELPER_URL + q };
  }

  // returnedID looks for the string the realm returns from CreateElection,
  // printed as ("3" string), in whatever the wallet passes back. '' if absent.
  function returnedID(res) {
    var seen = [];
    (function walk(v, depth) {
      if (depth > 4 || v == null) return;
      if (typeof v === 'string') {
        seen.push(v);
        try { if (/^[A-Za-z0-9+/=]{8,}$/.test(v)) seen.push(atobSafe(v)); } catch (e) { /* not base64 */ }
        return;
      }
      if (typeof v === 'object') Object.keys(v).forEach(function (k) { walk(v[k], depth + 1); });
    })(res, 0);
    for (var i = 0; i < seen.length; i++) {
      var m = seen[i].match(/\("([1-9][0-9]{0,18})" string\)/);
      if (m) return m[1];
    }
    return '';
  }

  function atobSafe(b64) {
    if (typeof root.atob === 'function') return root.atob(b64);
    return Buffer.from(b64, 'base64').toString('binary');
  }

  var api = {
    CONFIG: CONFIG, canonical: canonical, commitment: commitment, rollHash: rollHash,
    sha256Hex: sha256Hex, newSalt: newSalt, saltError: saltError, slugError: slugError,
    electionIDError: electionIDError, isAddress: isAddress, addressError: addressError,
    txCommand: txCommand, findAddresses: findAddresses, parseCandidates: parseCandidates,
    NETWORKS: NETWORKS, useLinkNetwork: useLinkNetwork,
    timetableError: timetableError, nameError: nameError, voterList: voterList, batches: batches,
    queryEscape: queryEscape, shareLinks: shareLinks, returnedID: returnedID,
  };
  if (typeof module !== 'undefined' && module.exports) module.exports = api;
  root.Chapter = api;
})(typeof globalThis !== 'undefined' ? globalThis : this);
