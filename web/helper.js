// UI wiring for helper.html. All values stay in this page.
(function () {
  'use strict';
  var C = window.Chapter;
  var $ = function (id) { return document.getElementById(id); };
  var W = window.ChapterWallet;
  var mode = 'seal';
  var wallet = null;        // { address, chainId } once connected
  var pending = null;       // { func, args } for the last built command
  var saltWarned = false;   // the salt warning is shown once before sealing

  // Prefill organisation and election from ?org=..&e=.. (links from the
  // election page). Nothing is sent anywhere.
  var params = new URLSearchParams(window.location.search);
  if (params.get('org')) $('org').value = params.get('org');
  if (params.get('e')) $('eid').value = params.get('e');

  function setMode(m) {
    mode = m;
    var sealing = m === 'seal';
    $('tab-seal').setAttribute('aria-pressed', String(sealing));
    $('tab-open').setAttribute('aria-pressed', String(!sealing));
    $('step-seal').className = sealing ? 'on' : '';
    $('step-open').className = sealing ? '' : 'on';
    $('salt-tools').hidden = !sealing;
    $('salt').placeholder = sealing ? 'Press New salt' : 'Paste the salt you saved';
    $('main').textContent = sealing ? 'Seal my vote' : 'Make the open command';
    $('intro').textContent = sealing
      ? 'Fill in the election and your choice. The helper makes a sealed vote that hides your choice until you open it.'
      : 'Use the same candidate and salt you used to seal. Open your vote during the reveal window.';
    $('out').hidden = true;
    pending = null;
    showError('');
  }

  // ---- Adena wallet (optional) ----

  function setWalletBar(state, text) {
    var bar = $('wallet');
    var btn = $('wallet-connect');
    bar.className = state === 'connected' ? 'wallet connected' : 'wallet';
    $('wallet-status').textContent = text;
    btn.disabled = state === 'busy';
    if (state === 'missing') btn.textContent = 'Get Adena';
    else if (state === 'busy') btn.textContent = 'Connecting...';
    else if (state === 'connected') btn.textContent = 'Reconnect';
    else btn.textContent = 'Connect Adena';
    $('wallet-title').textContent = state === 'connected' ? 'Adena connected' : 'Adena wallet (optional)';
  }

  function showWalletState() {
    if (wallet) {
      setWalletBar('connected', W.shortAddress(wallet.address) + ' on ' + C.CONFIG.chainId + '. Your address is filled in from the wallet.');
    } else if (W.isInstalled()) {
      setWalletBar('idle', 'Connect to fill in your address and send your vote from the wallet. You can also copy a gnokey command instead.');
    } else {
      setWalletBar('missing', 'Adena is not installed in this browser. You can still copy the gnokey command, or install Adena and reload this page.');
    }
  }

  function connectWallet() {
    if (!W.isInstalled()) {
      window.open(W.INSTALL_URL, '_blank', 'noopener');
      return;
    }
    setWalletBar('busy', 'Approve the connection in the Adena window.');
    W.connect().then(function (acc) {
      wallet = acc;
      $('me').value = acc.address;
      showWalletState();
      refreshSendBox();
    }, function (err) {
      wallet = null;
      showWalletState();
      $('wallet-status').textContent = (err && err.message) || 'Could not connect to Adena.';
      refreshSendBox();
    });
  }

  function refreshSendBox() {
    var show = !!(wallet && pending);
    $('send-box').hidden = !show;
    $('send').disabled = false;
    $('send').textContent = mode === 'seal' ? 'Seal with Adena' : 'Open with Adena';
    var what = mode === 'seal' ? 'seal (commit)' : 'open (reveal)';
    $('cmd-title').textContent = show ? 'Or run the command to ' + what + ' with gnokey' : 'Command to ' + what;
    if (!show) $('send-result').hidden = true;
  }

  function showSendResult(ok, text) {
    var r = $('send-result');
    r.className = ok ? 'note ok' : 'note error';
    r.textContent = text;
    r.hidden = false;
  }

  function sendWithWallet() {
    if (!wallet || !pending) return;
    var v = values();
    if (v.me !== wallet.address) {
      showSendResult(false, 'Your address in the form is not the Adena account (' + W.shortAddress(wallet.address) + '). Press Reconnect, then make the command again.');
      return;
    }
    if (pending.func === 'Commit' && !saltWarned) {
      saltWarned = true;
      showSendResult(false, 'Before you seal: download or write down your salt. Without it you cannot open your vote. Press Seal with Adena again when it is saved.');
      return;
    }
    $('send').disabled = true;
    $('send').textContent = 'Waiting for Adena...';
    W.send(wallet.address, pending.func, pending.args).then(function (res) {
      refreshSendBox();
      showSendResult(res.ok, res.ok && pending.func === 'Commit'
        ? res.text + ' Your vote is sealed. Come back during the reveal window and choose Open my vote.'
        : res.ok ? res.text + ' Your vote is open and counted.' : res.text);
    });
  }

  function showError(msg, fieldId) {
    ['org', 'eid', 'me', 'cand', 'salt'].forEach(function (id) { $(id).removeAttribute('aria-invalid'); });
    $('error').hidden = !msg;
    $('error').textContent = msg;
    if (fieldId) {
      $(fieldId).setAttribute('aria-invalid', 'true');
      $(fieldId).focus();
    }
  }

  function values() {
    return {
      org: $('org').value.trim(),
      eid: $('eid').value.trim(),
      me: $('me').value.trim(),
      cand: $('cand').value.trim(),
      salt: $('salt').value.trim(),
    };
  }

  function check(v) {
    var tests = [
      ['org', C.slugError(v.org)],
      ['eid', C.electionIDError(v.eid)],
      ['me', C.addressError(v.me, 'Your address')],
      ['cand', C.addressError(v.cand, 'The candidate')],
      ['salt', C.saltError(v.salt)],
    ];
    for (var i = 0; i < tests.length; i++) {
      if (tests[i][1]) { showError(tests[i][1], tests[i][0]); return false; }
    }
    showError('');
    return true;
  }

  $('wallet-connect').addEventListener('click', connectWallet);
  $('send').addEventListener('click', sendWithWallet);
  $('download').addEventListener('click', function () { saltWarned = true; });

  $('tab-seal').addEventListener('click', function () { setMode('seal'); });
  $('tab-open').addEventListener('click', function () { setMode('open'); });

  $('new-salt').addEventListener('click', function () {
    $('salt').value = C.newSalt(20);
    $('out').hidden = true;
  });

  $('download').addEventListener('click', function () {
    var v = values();
    if (C.saltError(v.salt)) { showError('Press New salt first.', 'salt'); return; }
    C.commitment(v.org, v.eid, v.me, v.cand, v.salt).then(function (h) {
      var text = [
        'Chapter sealed vote. Keep this file private until you open your vote.',
        'organisation: ' + v.org,
        'election: ' + v.eid,
        'voter: ' + v.me,
        'candidate: ' + v.cand,
        'salt: ' + v.salt,
        'sealed hash: ' + h,
        '',
      ].join('\n');
      var blob = new Blob([text], { type: 'text/plain' });
      var a = document.createElement('a');
      a.href = URL.createObjectURL(blob);
      a.download = 'chapter-salt-' + (v.org || 'org') + '-' + (v.eid || 'e') + '.txt';
      document.body.appendChild(a);
      a.click();
      setTimeout(function () { URL.revokeObjectURL(a.href); a.remove(); }, 0);
    });
  });

  $('cand-list').addEventListener('input', function () {
    var found = C.findAddresses($('cand-list').value);
    var pick = $('cand-pick');
    pick.textContent = '';
    if (found.length === 0) { pick.hidden = true; return; }
    var first = document.createElement('option');
    first.value = '';
    first.textContent = 'Choose one of ' + found.length + ' candidates';
    pick.appendChild(first);
    found.forEach(function (a) {
      var o = document.createElement('option');
      o.value = a;
      o.textContent = a;
      pick.appendChild(o);
    });
    pick.hidden = false;
  });
  $('cand-pick').addEventListener('change', function () {
    if ($('cand-pick').value) $('cand').value = $('cand-pick').value;
  });

  $('form').addEventListener('submit', function (e) {
    e.preventDefault();
    var v = values();
    if (!check(v)) return;
    C.commitment(v.org, v.eid, v.me, v.cand, v.salt).then(function (h) {
      var sealing = mode === 'seal';
      $('hash-box').hidden = !sealing;
      $('hash').textContent = h;
      $('cmd-title').textContent = sealing ? 'Command to seal (commit)' : 'Command to open (reveal)';
      $('cmd').textContent = sealing
        ? C.txCommand('Commit', [v.org, v.eid, h])
        : C.txCommand('Reveal', [v.org, v.eid, v.cand, v.salt]);
      $('next').textContent = sealing
        ? 'Save your salt first. Then run the command with your key. Wait for the reveal window on the election page, then come back and choose Open my vote.'
        : 'Run it before the reveal deadline. The realm checks it against your sealed hash ' + h.slice(0, 12) + '... and counts your vote.';
      $('copy').textContent = 'Copy command';
      $('copy').className = '';
      $('step-wait').className = sealing ? 'on' : '';
      pending = sealing
        ? { func: 'Commit', args: [v.org, v.eid, h] }
        : { func: 'Reveal', args: [v.org, v.eid, v.cand, v.salt] };
      refreshSendBox();
      $('out').hidden = false;
    });
  });

  $('copy').addEventListener('click', function () {
    var text = $('cmd').textContent;
    var done = function () { $('copy').textContent = 'Copied'; $('copy').className = 'done'; };
    if (navigator.clipboard && navigator.clipboard.writeText) {
      navigator.clipboard.writeText(text).then(done, function () { showError('Copy failed. Select the command and copy it by hand.'); });
    } else {
      showError('Copy is not available here. Select the command and copy it by hand.');
    }
  });

  setMode('seal');
  showWalletState();
  // Adena may inject window.adena after this script runs.
  window.addEventListener('load', function () {
    showWalletState();
    W.onChange(function (change) {
      if (!wallet) return;
      if (change.address) {
        wallet.address = change.address;
        $('me').value = change.address;
        $('out').hidden = true;
        pending = null;
        showWalletState();
      }
      if (change.chainId && change.chainId !== C.CONFIG.chainId) {
        wallet = null;
        pending = null;
        $('out').hidden = true;
        setWalletBar('idle', 'Adena switched to ' + change.chainId + '. Chapter runs on ' + C.CONFIG.chainId + '. Press Connect Adena to switch back.');
      }
    });
  });
})();
