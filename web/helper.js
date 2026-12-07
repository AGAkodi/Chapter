// UI wiring for helper.html. All values stay in this page.
(function () {
  'use strict';
  var C = window.Chapter;
  var $ = function (id) { return document.getElementById(id); };
  var mode = 'seal';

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
    showError('');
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
})();
