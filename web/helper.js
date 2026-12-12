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

  // Candidates from the "Vote in this election" link. Voters pick a name;
  // the address behind it goes into the hidden-by-default #cand field.
  var linkError = C.useLinkNetwork(window.location.search);
  var listed = linkError ? [] : C.parseCandidates(window.location.search);

  function fillPicker(items, prompt) {
    var pick = $('cand-pick');
    pick.textContent = '';
    var first = document.createElement('option');
    first.value = '';
    first.textContent = prompt;
    pick.appendChild(first);
    items.forEach(function (it) {
      var o = document.createElement('option');
      o.value = it.address;
      o.textContent = it.name;
      pick.appendChild(o);
    });
    pick.hidden = items.length === 0;
    $('cand-none').hidden = items.length > 0;
  }

  function candidateName(addr) {
    for (var i = 0; i < listed.length; i++) if (listed[i].address === addr) return listed[i].name;
    return '';
  }

  if (listed.length) fillPicker(listed, 'Choose a candidate');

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

  // ---- Adena wallet (required to vote) ----

  function setWalletBar(state, text) {
    var btn = $('wallet-connect');
    $('wallet').className = state === 'connected' ? 'wallet connected' : 'wallet';
    var status = $('wallet-status');
    status.textContent = text;
    if (state === 'missing') {
      status.appendChild(document.createTextNode(' '));
      var link = document.createElement('a');
      link.href = W.INSTALL_URL;
      link.target = '_blank';
      link.rel = 'noopener';
      link.textContent = 'Get Adena at adena.app';
      status.appendChild(link);
    }
    btn.disabled = state === 'busy' || state === 'checking';
    btn.textContent = { missing: 'Check again', busy: 'Connecting...', checking: 'Checking...', connected: 'Reconnect' }[state] || 'Connect Adena';
    $('wallet-title').textContent = state === 'connected' ? 'Wallet connected' : 'Connect your wallet to vote';
    var on = state === 'connected';
    $('main').disabled = !on;
    $('main-hint').hidden = on;
  }

  function showWalletState() {
    if (wallet) {
      setWalletBar('connected', W.shortAddress(wallet.address) + ' on ' + C.CONFIG.chainId + '. Your vote will be signed by this wallet.');
    } else if (W.isInstalled()) {
      setWalletBar('idle', 'Connect Adena to vote. Your wallet signs your vote, which proves it comes from you.');
    } else {
      setWalletBar('missing', 'Adena was not found in this browser. Install it, or open this page in the browser where Adena is installed (Chrome, Brave or Edge), unlock it and press Check again. The browser inside the Claude app cannot run extensions.');
    }
  }

  function connectWallet() {
    setWalletBar('checking', 'Looking for Adena...');
    W.waitForAdena(1500).then(function (found) {
      if (!found) { showWalletState(); return; }
      setWalletBar('busy', 'Approve the connection in the Adena window. If no window opens, click the Adena icon in your browser toolbar.');
      return W.connect().then(function (acc) {
        listenOnce();
        wallet = acc;
        $('me').value = acc.address;
        showWalletState();
        refreshSendBox();
      }, function (err) {
        wallet = null;
        $('me').value = '';
        showWalletState();
        $('wallet-status').textContent = (err && err.message) || 'Could not connect to Adena.';
        refreshSendBox();
      });
    });
  }

  // Account and network events; registered after Adena is present.
  var listening = false;
  function listenOnce() {
    if (listening) return;
    listening = true;
    W.onChange(function (change) {
      if (!wallet) return;
      if (change.address && change.address !== wallet.address) {
        forgetWallet('You switched accounts in Adena. Press Connect Adena to use the new account.');
      }
      if (change.chainId && change.chainId !== C.CONFIG.chainId) {
        forgetWallet('Adena switched to ' + change.chainId + '. Chapter runs on ' + C.CONFIG.chainId + '. Press Connect Adena to switch back.');
      }
    });
  }

  function forgetWallet(text) {
    wallet = null;
    pending = null;
    $('me').value = '';
    $('out').hidden = true;
    showWalletState();
    if (text) $('wallet-status').textContent = text;
  }

  function refreshSendBox() {
    var show = !!(wallet && pending);
    $('send-box').hidden = !show;
    $('send').disabled = false;
    $('send').textContent = mode === 'seal' ? 'Seal with Adena' : 'Open with Adena';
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
    // Keep the function name: an account switch while Adena is open clears
    // pending, and the result must still be shown.
    var func = pending.func;
    $('send').disabled = true;
    $('send').textContent = 'Waiting for Adena...';
    W.send(wallet.address, func, pending.args).then(function (res) {
      refreshSendBox();
      showSendResult(res.ok, res.ok && func === 'Commit'
        ? res.text + ' Your vote is sealed. Come back during the reveal window and choose Open my vote.'
        : res.ok ? res.text + ' Your vote is open and counted.' : res.text);
    });
  }

  function showError(msg, fieldId) {
    ['org', 'eid', 'me', 'cand', 'cand-pick', 'salt'].forEach(function (id) { $(id).removeAttribute('aria-invalid'); });
    $('error').hidden = !msg;
    $('error').textContent = msg;
    // With a picker on screen, point at it rather than the folded address box.
    if (fieldId === 'cand' && !$('cand-pick').hidden && !$('cand-manual').open) fieldId = 'cand-pick';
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
      ['cand', v.cand === '' ? 'Choose a candidate.' : C.addressError(v.cand, 'The candidate')],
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
        'candidate: ' + (candidateName(v.cand) ? candidateName(v.cand) + ' (' + v.cand + ')' : v.cand),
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
      saltWarned = true; // the file exists, so the warning before sealing is not needed
      setTimeout(function () { URL.revokeObjectURL(a.href); a.remove(); }, 0);
    });
  });

  $('cand-list').addEventListener('input', function () {
    var found = C.findAddresses($('cand-list').value);
    if (found.length === 0 && listed.length) { fillPicker(listed, 'Choose a candidate'); return; }
    fillPicker(found.map(function (a) { return { address: a, name: a }; }), 'Choose one of ' + found.length + ' candidates');
  });
  $('cand-pick').addEventListener('change', function () {
    $('cand').value = $('cand-pick').value;
  });

  $('form').addEventListener('submit', function (e) {
    e.preventDefault();
    if (!wallet) { showError('Connect Adena first.'); return; }
    var v = values();
    if (!check(v)) return;
    C.commitment(v.org, v.eid, v.me, v.cand, v.salt).then(function (h) {
      var sealing = mode === 'seal';
      $('hash-box').hidden = !sealing;
      $('hash').textContent = h;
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
  if (linkError) showError(linkError);
  setWalletBar('checking', 'Looking for the Adena wallet...');
  W.waitForAdena(1500).then(showWalletState);
})();
