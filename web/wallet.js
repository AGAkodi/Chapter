// Optional Adena wallet support for the ballot helper.
//
// Based on the Adena docs (https://docs.adena.app/integrations/) and the
// request types in onbloc/adena-wallet packages/adena-extension/src/inject/types/
// transactions.ts. The page talks only to the injected window.adena object.
// Adena signs and broadcasts; this page makes no network calls itself.
//
// Pure parts (buildCallRequest, describeResult, shortAddress) also run in Node
// for web/test.mjs.
(function (root) {
  'use strict';

  var INSTALL_URL = 'https://adena.app/';
  var APP_NAME = 'Chapter';

  function config() {
    return root.Chapter.CONFIG;
  }

  function shortAddress(a) {
    return a && a.length > 14 ? a.slice(0, 8) + '...' + a.slice(-6) : (a || '');
  }

  // One /vm.m_call message, in the shape Adena's DoContract expects.
  // Gas is not part of the request: Adena estimates and shows the fee.
  function buildCallRequest(caller, func, args) {
    var c = config();
    return {
      messages: [{
        type: '/vm.m_call',
        value: {
          caller: caller,
          send: '',
          max_deposit: '',
          pkg_path: c.realmPath,
          func: func,
          args: args.map(String),
        },
      }],
      memo: 'Chapter ' + func,
      networkInfo: { chainId: c.chainId, rpcUrl: c.remote },
    };
  }

  // Pull the realm's panic text out of a failed transaction, if there is one.
  function realmError(res) {
    var d = (res && res.data) || {};
    var text = [d.log, d.error && (d.error.message || d.error), res && res.message]
      .filter(function (x) { return typeof x === 'string' && x; }).join('\n');
    var m = text.match(/VM panic: ([^\n]+)/) || text.match(/panic: ([^\n]+)/);
    return m ? m[1].trim() : '';
  }

  // Turn any Adena response into { ok, text } in plain words. Match on `type`,
  // as the Adena errors page advises, not on code or message.
  function describeResult(res) {
    var type = (res && res.type) || '';
    var d = (res && res.data) || {};
    switch (type) {
      case 'TRANSACTION_SUCCESS':
        return { ok: true, hash: d.hash || '', text: 'Sent. Transaction ' + (d.hash || '') + (d.height ? ' in block ' + d.height : '') + '.' };
      case 'TRANSACTION_REJECTED':
        return { ok: false, text: 'You cancelled the transaction in Adena. Nothing was sent.' };
      case 'TRANSACTION_FAILED': {
        var why = realmError(res);
        return { ok: false, text: why ? 'The realm refused it: ' + why + '.' : 'The transaction failed. ' + (res.message || '') };
      }
      case 'WALLET_LOCKED':
        return { ok: false, text: 'Adena is locked. Unlock it and try again.' };
      case 'NOT_CONNECTED':
        return { ok: false, text: 'Connect Adena first.' };
      case 'UNRESOLVED_TRANSACTION_EXISTS':
        return { ok: false, text: 'Another Adena window is still open. Finish or close it, then try again.' };
      case 'ACCOUNT_MISMATCH':
        return { ok: false, text: 'The address in the form is not the account selected in Adena.' };
      case 'NETWORK_TIMEOUT':
        return { ok: false, text: 'The network did not answer in time. Check the election page before you try again, the vote may have gone through.' };
      default: {
        var why2 = realmError(res);
        if (why2) return { ok: false, text: 'The realm refused it: ' + why2 + '.' };
        return { ok: false, text: 'Adena said: ' + ((res && (res.message || res.type)) || 'no answer') + '.' };
      }
    }
  }

  function adena() {
    return root.adena;
  }

  function isInstalled() {
    return !!adena();
  }

  // Adena adds window.adena from a content script after the page loads, so
  // wait a little before deciding it is missing.
  function waitForAdena(ms) {
    return new Promise(function (resolve) {
      var waited = 0;
      (function poll() {
        if (adena() || waited >= ms) { resolve(!!adena()); return; }
        waited += 100;
        setTimeout(poll, 100);
      })();
    });
  }

  function fail(type, message) {
    var e = new Error(message);
    e.type = type;
    return e;
  }

  // Connect and make sure Adena is on the configured network. Resolves with
  // { address, chainId }.
  function connect() {
    var w = adena();
    var c = config();
    if (!w) return Promise.reject(fail('NOT_INSTALLED', 'Adena is not installed.'));
    return w.AddEstablish(APP_NAME).then(function (res) {
      if (res.type !== 'CONNECTION_SUCCESS' && res.type !== 'ALREADY_CONNECTED') {
        throw fail(res.type, res.type === 'CONNECTION_REJECTED'
          ? 'You declined the connection in Adena.'
          : describeResult(res).text);
      }
      return w.GetNetwork();
    }).then(function (net) {
      if (net.status !== 'success') throw fail(net.type, describeResult(net).text);
      if (net.data.chainId === c.chainId) return null;
      return switchNetwork(w, c);
    }).then(function () {
      return w.GetAccount();
    }).then(function (acc) {
      if (acc.status !== 'success') throw fail(acc.type, describeResult(acc).text);
      return { address: acc.data.address, chainId: acc.data.chainId };
    });
  }

  function switchNetwork(w, c) {
    return w.SwitchNetwork(c.chainId).then(function (res) {
      if (res.type === 'SWITCH_NETWORK_SUCCESS' || res.type === 'REDUNDANT_CHANGE_REQUEST') return null;
      if (res.type === 'UNADDED_NETWORK') {
        return w.AddNetwork({ chainId: c.chainId, chainName: c.chainName || c.chainId, rpcUrl: c.remote }).then(function (add) {
          if (add.type !== 'ADD_NETWORK_SUCCESS' && add.type !== 'NETWORK_ALREADY_EXISTS') {
            throw fail(add.type, 'Adena did not add the ' + c.chainId + ' network.');
          }
          return w.SwitchNetwork(c.chainId);
        }).then(function (again) {
          if (again.type !== 'SWITCH_NETWORK_SUCCESS' && again.type !== 'REDUNDANT_CHANGE_REQUEST') {
            throw fail(again.type, 'Switch Adena to ' + c.chainId + ' and try again.');
          }
          return null;
        });
      }
      throw fail(res.type, res.type === 'SWITCH_NETWORK_REJECTED'
        ? 'You declined the network switch. Chapter runs on ' + c.chainId + '.'
        : 'Switch Adena to ' + c.chainId + ' and try again.');
    });
  }

  // Sign and broadcast one realm call. Resolves with describeResult's object,
  // plus the wallet's raw answer as `raw` (it can carry the call's return value).
  function send(caller, func, args) {
    var w = adena();
    if (!w) return Promise.resolve({ ok: false, text: 'Adena is not installed.' });
    return w.DoContract(buildCallRequest(caller, func, args)).then(function (res) {
      var out = describeResult(res);
      out.raw = res;
      return out;
    }, function (err) {
      return { ok: false, text: 'Adena could not send it: ' + ((err && err.message) || err) + '.' };
    });
  }

  function onChange(handler) {
    var w = adena();
    if (!w || typeof w.On !== 'function') return;
    w.On('changedAccount', function (address) { handler({ address: address }); });
    w.On('changedNetwork', function (chainId) { handler({ chainId: chainId }); });
  }

  var api = {
    INSTALL_URL: INSTALL_URL, buildCallRequest: buildCallRequest, describeResult: describeResult,
    shortAddress: shortAddress, isInstalled: isInstalled, waitForAdena: waitForAdena, connect: connect, send: send, onChange: onChange,
  };
  if (typeof module !== 'undefined' && module.exports) module.exports = api;
  root.ChapterWallet = api;
})(typeof globalThis !== 'undefined' ? globalThis : this);
