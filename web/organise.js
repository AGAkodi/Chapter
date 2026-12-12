// UI wiring for organise.html: the election head's page. Every action is a
// realm call signed and sent by Adena. The page itself makes no network calls.
(function () {
  'use strict';
  var C = window.Chapter;
  var W = window.ChapterWallet;
  var $ = function (id) { return document.getElementById(id); };
  var wallet = null;   // { address, chainId } once connected
  var added = [];      // candidates added in this visit: { address, name }

  C.useLinkNetwork(window.location.search); // ?net=..&r=.. picks another listed network
  $('net-name').textContent = C.CONFIG.chainName || C.CONFIG.chainId;

  // ---- times ----

  function pad(n) { return (n < 10 ? '0' : '') + n; }
  function toLocalInput(d) {
    return d.getFullYear() + '-' + pad(d.getMonth() + 1) + '-' + pad(d.getDate()) + 'T' + pad(d.getHours()) + ':' + pad(d.getMinutes());
  }
  function toUnix(id) {
    var v = $(id).value;
    return v ? Math.floor(new Date(v).getTime() / 1000) : NaN;
  }
  // A short default timetable a club can use as is: 15 minutes to add
  // voters, half an hour of nomination, two hours of voting, two to open.
  (function defaults() {
    var t = Date.now() + 15 * 60000;
    var steps = [['t-nom', 0], ['t-nom-end', 30], ['t-vote', 35], ['t-vote-end', 155], ['t-reveal-end', 275]];
    steps.forEach(function (s) { $(s[0]).value = toLocalInput(new Date(t + s[1] * 60000)); });
  })();

  // ---- messages ----

  function showError(msg, fieldId) {
    $('error').hidden = !msg;
    $('error').textContent = msg;
    document.querySelectorAll('[aria-invalid]').forEach(function (el) { el.removeAttribute('aria-invalid'); });
    if (fieldId) { $(fieldId).setAttribute('aria-invalid', 'true'); $(fieldId).focus(); }
    return false;
  }
  function result(id, ok, text) {
    var r = $(id);
    r.className = ok ? 'note ok' : 'note error';
    r.textContent = text;
    r.hidden = false;
  }
  function step(n) {
    for (var i = 1; i <= 4; i++) $('st-' + i).className = i === n ? 'on' : '';
  }

  // ---- wallet ----

  var actions = ['el-create', 'voters-add', 'cand-add', 'org-create'];
  function setWallet(state, text) {
    $('wallet').className = state === 'connected' ? 'wallet connected' : 'wallet';
    $('wallet-status').textContent = text;
    $('wallet-title').textContent = state === 'connected' ? 'Wallet connected: you are the election head' : 'Connect your wallet';
    $('wallet-connect').disabled = state === 'busy';
    $('wallet-connect').textContent = state === 'connected' ? 'Reconnect' : state === 'missing' ? 'Check again' : 'Connect Adena';
    actions.forEach(function (id) { $(id).disabled = state !== 'connected'; });
  }
  function showWallet() {
    if (wallet) setWallet('connected', W.shortAddress(wallet.address) + ' on ' + C.CONFIG.chainId + '.');
    else if (W.isInstalled()) setWallet('idle', 'Connect Adena. The wallet you connect runs the election.');
    else setWallet('missing', 'Adena was not found. Open this page in the browser where Adena is installed (Chrome, Brave or Edge) and press Check again.');
  }
  var listening = false;
  $('wallet-connect').addEventListener('click', function () {
    setWallet('busy', 'Looking for Adena...');
    W.waitForAdena(1500).then(function (found) {
      if (!found) { showWallet(); return; }
      setWallet('busy', 'Approve the connection in the Adena window.');
      W.connect().then(function (acc) {
        wallet = acc;
        if (!listening) {
          listening = true;
          W.onChange(function (ch) {
            if (wallet && ((ch.address && ch.address !== wallet.address) || (ch.chainId && ch.chainId !== C.CONFIG.chainId))) {
              wallet = null;
              showWallet();
              $('wallet-status').textContent = 'Adena changed account or network. Press Connect Adena again.';
            }
          });
        }
        showWallet();
        refreshVoters();
      }, function (err) {
        wallet = null;
        showWallet();
        $('wallet-status').textContent = (err && err.message) || 'Could not connect to Adena.';
      });
    });
  });

  // send runs one realm call through Adena and reports in the given box.
  function send(func, args, box, busyId, okText) {
    var btn = $(busyId);
    var label = btn.textContent;
    btn.disabled = true;
    btn.textContent = 'Waiting for Adena...';
    return W.send(wallet.address, func, args).then(function (res) {
      btn.disabled = !wallet;
      btn.textContent = label;
      result(box, res.ok, res.ok ? okText + ' ' + res.text : res.text);
      return res;
    });
  }

  // ---- organisation ----

  function orgSlug() {
    var org = $('org').value.trim();
    var e = C.slugError(org);
    return e ? (showError(e, 'org'), '') : org;
  }

  $('f-org').addEventListener('submit', function (ev) {
    ev.preventDefault();
    if (!wallet) return showError('Connect Adena first.');
    var org = orgSlug();
    if (!org) return;
    var name = $('org-name').value.trim();
    var e = C.nameError(name, 'The organisation name');
    if (e) return showError(e, 'org-name');
    showError('');
    send('CreateOrg', [org, name], 'org-result', 'org-create', 'Organisation created. You are its election head.');
  });

  // ---- election ----

  $('f-el').addEventListener('submit', function (ev) {
    ev.preventDefault();
    if (!wallet) return showError('Connect Adena first.');
    var org = orgSlug();
    if (!org) return;
    var office = $('office').value.trim();
    if (C.slugError(office)) return showError('The office uses 3 to 32 lowercase letters, digits or -, for example president.', 'office');
    var tt = { nomStart: toUnix('t-nom'), nomEnd: toUnix('t-nom-end'), voteStart: toUnix('t-vote'), voteEnd: toUnix('t-vote-end'), revealEnd: toUnix('t-reveal-end') };
    // A minute of margin: the chain's block time can run a little ahead.
    var e = C.timetableError(tt, Math.floor(Date.now() / 1000) + 60);
    if (e) return showError(e + ' Check the five times.', 't-nom');
    var q = $('quorum').value.trim();
    if (!/^[1-9][0-9]{0,5}$/.test(q) || Number(q) > 100000) return showError('The quorum is a whole number from 1 to 100000.', 'quorum');
    showError('');
    send('CreateElection', [org, office, tt.nomStart, tt.nomEnd, tt.voteStart, tt.voteEnd, tt.revealEnd, q],
      'el-result', 'el-create', 'Election created.').then(function (res) {
      if (!res.ok) return;
      var id = C.returnedID(res.raw);
      if (id) {
        $('eid').value = id;
        $('el-result').textContent += ' Its number is ' + id + '.';
      } else {
        $('el-result').textContent += ' Find its number in the Elections table on the organisation page and type it below.';
      }
      refreshShare();
      step(2);
    });
  });

  function electionID() {
    var id = $('eid').value.trim();
    var e = C.electionIDError(id);
    return e ? (showError(e, 'eid'), '') : id;
  }

  // ---- voters ----

  function refreshVoters() {
    var list = C.voterList($('voters').value, wallet ? wallet.address : '');
    var n = list.addresses.length;
    $('voters-count').textContent = (n === 0 ? 'No addresses yet.' : n + (n === 1 ? ' address found.' : ' addresses found.')) +
      (list.officerRemoved ? ' Your own address was left out: the election head cannot vote.' : '') +
      (n > 100 ? ' They are sent in ' + C.batches(list.addresses).length + ' transactions of up to 100.' : '');
    var pick = $('cand-addr');
    var keep = pick.value;
    pick.textContent = '';
    var first = document.createElement('option');
    first.value = '';
    first.textContent = n ? 'Choose from the ' + n + ' voters above' : 'Choose from the voters above';
    pick.appendChild(first);
    list.addresses.forEach(function (a) {
      var o = document.createElement('option');
      o.value = a;
      o.textContent = a;
      pick.appendChild(o);
    });
    pick.value = keep;
    return list;
  }
  $('voters').addEventListener('input', refreshVoters);

  $('f-voters').addEventListener('submit', function (ev) {
    ev.preventDefault();
    if (!wallet) return showError('Connect Adena first.');
    var org = orgSlug();
    if (!org) return;
    var id = electionID();
    if (!id) return;
    var list = refreshVoters();
    if (list.addresses.length === 0) return showError('Paste at least one voter address.', 'voters');
    if (Date.now() / 1000 >= toUnix('t-nom') && !isNaN(toUnix('t-nom'))) {
      // Only a hint: the realm decides, using block time.
      result('voters-result', false, 'Nomination may already be open. The realm refuses new voters after that.');
    }
    showError('');
    var parts = C.batches(list.addresses);
    var done = 0;
    (function next() {
      if (done === parts.length) { step(3); return; }
      send('AddVoters', [org, id, parts[done].join(',')], 'voters-result', 'voters-add',
        parts.length > 1 ? 'Batch ' + (done + 1) + ' of ' + parts.length + ' added.' : parts[0].length + ' voters added.')
        .then(function (res) { if (res.ok) { done++; next(); } });
    })();
  });

  // ---- candidates ----

  $('cand-addr').addEventListener('change', function () { if ($('cand-addr').value) $('cand-addr-typed').value = ''; });

  $('f-cand').addEventListener('submit', function (ev) {
    ev.preventDefault();
    if (!wallet) return showError('Connect Adena first.');
    var org = orgSlug();
    if (!org) return;
    var id = electionID();
    if (!id) return;
    var addr = $('cand-addr-typed').value.trim() || $('cand-addr').value;
    if (!addr) return showError('Choose a candidate from the voters, or type an address.', 'cand-addr');
    var e = C.addressError(addr, 'The candidate address');
    if (e) return showError(e, 'cand-addr-typed');
    if (addr === wallet.address) return showError('The election head cannot be a candidate.', 'cand-addr');
    var name = $('cand-name').value.trim();
    e = C.nameError(name, 'The candidate name');
    if (e) return showError(e, 'cand-name');
    for (var i = 0; i < added.length; i++) {
      if (added[i].address === addr) return showError('That address is already a candidate.', 'cand-addr');
      if (added[i].name === name) return showError('That name is already used. Each candidate needs a different name.', 'cand-name');
    }
    showError('');
    send('AddCandidate', [org, id, addr, name], 'cand-result', 'cand-add', name + ' added.').then(function (res) {
      if (!res.ok) return;
      added.push({ address: addr, name: name });
      var li = document.createElement('li');
      li.textContent = name + ' (' + W.shortAddress(addr) + ')';
      $('cand-list').appendChild(li);
      $('cand-name').value = '';
      $('cand-addr-typed').value = '';
      $('cand-addr').value = '';
      refreshShare();
      step(4);
    });
  });

  // ---- share ----

  function refreshShare() {
    var org = $('org').value.trim();
    var id = $('eid').value.trim();
    var ready = !C.slugError(org) && !C.electionIDError(id);
    $('share-none').hidden = ready;
    $('share-links').hidden = !ready;
    if (!ready) return;
    var links = C.shareLinks(org, id, added);
    $('link-page').value = links.electionPage;
    $('link-ballot').value = links.ballot;
  }
  $('org').addEventListener('input', refreshShare);
  $('eid').addEventListener('input', refreshShare);

  function copier(btnId, inputId, label) {
    $(btnId).addEventListener('click', function () {
      var text = $(inputId).value;
      if (!navigator.clipboard || !navigator.clipboard.writeText) { $(inputId).select(); return showError('Copy is not available here. The link is selected: copy it by hand.'); }
      navigator.clipboard.writeText(text).then(function () {
        $(btnId).textContent = 'Copied';
        setTimeout(function () { $(btnId).textContent = label; }, 1500);
      }, function () { $(inputId).select(); showError('Copy failed. The link is selected: copy it by hand.'); });
    });
  }
  copier('copy-page', 'link-page', 'Copy election page link');
  copier('copy-ballot', 'link-ballot', 'Copy ballot link');

  setWallet('busy', 'Looking for the Adena wallet...');
  W.waitForAdena(1500).then(showWallet);
  refreshShare();
})();
