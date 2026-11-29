extends RefCounted
## Wallet bridge source for the web build (contract C10, chain lane).
##
## The JavaScript is embedded as a raw multi-line string so it rides the Godot web
## export without a change to export_presets.cfg (client lane). The Wallet autoload
## evaluates `SOURCE` through JavaScriptBridge; it is the only runtime entry point.
## Tests read `SOURCE` through `extract_source()` so the Node VM harness runs the
## same bytes the browser does.

const SOURCE: String = r"""// Wallet bridge for the web build (contract C10, chain lane).
//
// Installs `window.NFWallet`, a small coroutine-friendly surface Godot calls through
// `JavaScriptBridge.eval`. All methods return call ids; Godot polls `NFWallet.poll(id)`
// for the result `{done, value, error}`. The surface wraps either a browser Solana
// wallet (Phantom-like, `window.solana`) or a guest devnet keypair kept in
// `localStorage`.
//
// Dependencies:
// - `@solana/web3.js` IIFE at /vendor/solana-web3.iife.min.js (served by net, same
//   origin). Exposes `window.solanaWeb3`.
// - WebCrypto Ed25519 (built in to modern browsers) for guest arbitrary-message
//   signing. The guest's secret is converted to PKCS8 on the fly from the 32-byte
//   seed.
// - No bundled tweetnacl: web3.js signs transactions internally with the guest
//   `Keypair`; arbitrary messages use WebCrypto.
//
// Guest funding is served by the chain lane (`POST /api/guest/fund`, pending the C5
// change request). Without it the guest cannot pay rent for a roll; the bridge
// surfaces the funding error and never pretends.

(function install() {
  if (window.NFWallet && window.NFWallet.__noonfall) return;

  var KP_STORAGE_KEY = "noonfall.guestKeypair.v1";
  var BUNDLE_URL = "/vendor/solana-web3.iife.min.js";

  var state = {
    web3Ready: null,
    extension: null,
    guest: null,
    guestFunded: false,
    publicKey: "",
    mode: "",
    pending: new Map(),
    nextId: 1,
    connection: null,
  };

  function loadWeb3() {
    if (state.web3Ready) return state.web3Ready;
    state.web3Ready = new Promise(function (resolve, reject) {
      if (window.solanaWeb3) return resolve(window.solanaWeb3);
      var s = document.createElement("script");
      s.src = BUNDLE_URL;
      s.async = true;
      s.onload = function () {
        if (window.solanaWeb3) resolve(window.solanaWeb3);
        else reject(new Error("solanaWeb3 not on window after bundle load"));
      };
      s.onerror = function () { reject(new Error("failed to load " + BUNDLE_URL)); };
      document.head.appendChild(s);
    });
    return state.web3Ready;
  }

  function spawn(fn) {
    var id = state.nextId++;
    var slot = { done: false, value: null, error: null };
    state.pending.set(id, slot);
    Promise.resolve().then(fn).then(
      function (value) { slot.value = value === undefined ? null : value; slot.done = true; },
      function (err) { slot.error = String(err && err.message ? err.message : err); slot.done = true; }
    );
    return id;
  }

  function hasExtension() {
    return !!(window.solana && typeof window.solana.connect === "function");
  }

  function loadGuest() {
    if (state.guest) return state.guest;
    var raw = window.localStorage.getItem(KP_STORAGE_KEY);
    if (!raw) return null;
    try {
      var parsed = JSON.parse(raw);
      var secretKey = Uint8Array.from(parsed.secretKey);
      if (secretKey.length !== 64) throw new Error("bad secret length");
      state.guestFunded = !!parsed.funded;
      state.guest = { publicKey: parsed.publicKey, secretKey: secretKey };
      return state.guest;
    } catch (_) {
      window.localStorage.removeItem(KP_STORAGE_KEY);
      return null;
    }
  }

  function newGuest(web3) {
    var kp = web3.Keypair.generate();
    var publicKey = kp.publicKey.toBase58();
    var secretKey = Array.from(kp.secretKey);
    window.localStorage.setItem(KP_STORAGE_KEY, JSON.stringify({ publicKey: publicKey, secretKey: secretKey, funded: false }));
    state.guestFunded = false;
    state.guest = { publicKey: publicKey, secretKey: kp.secretKey };
    return state.guest;
  }

  function markGuestFunded() {
    if (!state.guest) return;
    var raw = window.localStorage.getItem(KP_STORAGE_KEY);
    if (!raw) return;
    try {
      var parsed = JSON.parse(raw);
      parsed.funded = true;
      window.localStorage.setItem(KP_STORAGE_KEY, JSON.stringify(parsed));
      state.guestFunded = true;
    } catch (_) { /* leave as is */ }
  }

  function fundGuestOnce() {
    if (!state.guest || state.guestFunded) return Promise.resolve();
    return fetch("/api/guest/fund", {
      method: "POST",
      headers: { "content-type": "application/json" },
      body: JSON.stringify({ wallet: state.guest.publicKey }),
    }).then(function (r) {
      if (!r.ok) {
        return r.text().catch(function () { return ""; }).then(function (text) {
          throw new Error("guest funding refused (" + r.status + "): " + String(text).slice(0, 200));
        });
      }
      markGuestFunded();
    });
  }

  // `asGuest` (the character screen's "Play as a guest"): the guest keypair even when a browser
  // wallet is installed, since an extension set to another cluster cannot sign devnet rolls (T-191).
  function connect(asGuest) {
    return loadWeb3().then(function (web3) {
      if (!asGuest && hasExtension()) {
        return Promise.resolve(window.solana.connect()).then(function (res) {
          var pk = res && res.publicKey ? res.publicKey : window.solana.publicKey;
          if (!pk) throw new Error("extension connect returned no public key");
          state.extension = window.solana;
          state.mode = "extension";
          state.publicKey = pk.toBase58 ? pk.toBase58() : String(pk);
          return state.publicKey;
        });
      }
      var kp = loadGuest() || newGuest(web3);
      state.mode = "guest";
      state.publicKey = kp.publicKey;
      return fundGuestOnce().then(function () { return state.publicKey; });
    });
  }

  // PKCS8 wrapper for an Ed25519 32-byte seed. Fixed header: SEQUENCE of (version,
  // AlgorithmIdentifier ed25519, OCTET STRING containing OCTET STRING of seed).
  function pkcs8FromSeed(seed) {
    var header = new Uint8Array([
      0x30, 0x2e, 0x02, 0x01, 0x00,
      0x30, 0x05, 0x06, 0x03, 0x2b, 0x65, 0x70,
      0x04, 0x22, 0x04, 0x20,
    ]);
    var out = new Uint8Array(header.length + 32);
    out.set(header, 0);
    out.set(seed, header.length);
    return out;
  }

  function signMessage(text) {
    return loadWeb3().then(function () {
      var encoded = new TextEncoder().encode(text);
      if (state.mode === "extension") {
        return Promise.resolve(state.extension.signMessage(encoded, "utf8")).then(function (res) {
          var sig = res && res.signature ? res.signature : res;
          return base58Encode(new Uint8Array(sig));
        });
      }
      if (state.mode === "guest") {
        var seed = state.guest.secretKey.slice(0, 32);
        var pkcs8 = pkcs8FromSeed(seed);
        return window.crypto.subtle.importKey("pkcs8", pkcs8, { name: "Ed25519" }, false, ["sign"])
          .then(function (key) { return window.crypto.subtle.sign({ name: "Ed25519" }, key, encoded); })
          .then(function (sig) { return base58Encode(new Uint8Array(sig)); });
      }
      throw new Error("wallet not connected");
    });
  }

  // A signed guest transaction goes to the server's relay (`POST /api/guest/tx`, proposed to net in
  // T-191) when the server has one: it sends to the server's own cluster (devnet, or the in-memory
  // program of local play) and answers with the signature once confirmed. A server without the
  // route answers 404 and the bridge sends to devnet itself, as before.
  function sendViaServer(serialized) {
    return fetch("/api/guest/tx", {
      method: "POST",
      headers: { "content-type": "application/json" },
      body: JSON.stringify({ transaction: bytesToBase64(serialized) }),
    }).then(function (r) {
      if (r.status === 404) return null;
      return r.text().catch(function () { return ""; }).then(function (text) {
        var body = null;
        try { body = JSON.parse(text); } catch (_) { body = null; }
        if (!r.ok) throw new Error("the server refused the transaction (" + r.status + "): " + String((body && body.error) || text).slice(0, 200));
        // A 2xx without a signature is not the relay: send the transaction to devnet as before.
        return body && body.signature ? String(body.signature) : null;
      });
    });
  }

  function getConnection(web3) {
    if (state.connection) return state.connection;
    state.connection = new web3.Connection(web3.clusterApiUrl("devnet"), "confirmed");
    return state.connection;
  }

  // Signs and submits a transaction built by the server. The server sets the fee payer
  // (owner for a roll, authority for a reveal) and any co-signer slot it needs. The
  // wallet only adds its own signature; `VersionedTransaction.sign` and
  // `Transaction.partialSign` both preserve the existing signatures at other indices.
  function signAndSend(transactionBase64) {
    return loadWeb3().then(function (web3) {
      var bytes = base64ToBytes(transactionBase64);
      var tx;
      var versioned = false;
      try {
        tx = web3.VersionedTransaction.deserialize(bytes);
        versioned = true;
      } catch (_) {
        tx = web3.Transaction.from(bytes);
      }
      if (state.mode === "extension") {
        return Promise.resolve(state.extension.signAndSendTransaction(tx)).then(function (sent) {
          var signature = sent && sent.signature ? String(sent.signature) : "";
          if (!signature) throw new Error("wallet returned no transaction signature");
          return getConnection(web3).confirmTransaction(signature, "confirmed").then(function (confirmation) {
            if (confirmation.value.err) throw new Error("transaction failed on devnet");
            return signature;
          });
        });
      }
      if (state.mode === "guest") {
        var kp = web3.Keypair.fromSecretKey(state.guest.secretKey);
        if (versioned) tx.sign([kp]);
        else tx.partialSign(kp);
        var serialized = tx.serialize();
        return sendViaServer(serialized).then(function (relayed) {
          if (relayed) return relayed;
          var conn = getConnection(web3);
          return conn.sendRawTransaction(serialized, { skipPreflight: false }).then(function (signature) {
            return conn.confirmTransaction(signature, "confirmed").then(function (res) {
              if (res && res.value && res.value.err) {
                throw new Error("transaction failed on devnet: " + JSON.stringify(res.value.err));
              }
              return String(signature);
            });
          });
        });
      }
      throw new Error("wallet not connected");
    });
  }

  // Minimal base58 / base64 so the bridge has no runtime dependency beyond web3.js.
  var B58 = "123456789ABCDEFGHJKLMNPQRSTUVWXYZabcdefghijkmnopqrstuvwxyz";
  function base58Encode(bytes) {
    var zeros = 0;
    while (zeros < bytes.length && bytes[zeros] === 0) zeros++;
    var digits = [0];
    for (var i = zeros; i < bytes.length; i++) {
      var carry = bytes[i];
      for (var j = 0; j < digits.length; j++) {
        carry += digits[j] << 8;
        digits[j] = carry % 58;
        carry = (carry / 58) | 0;
      }
      while (carry > 0) { digits.push(carry % 58); carry = (carry / 58) | 0; }
    }
    var out = "";
    for (var k = 0; k < zeros; k++) out += "1";
    for (var m = digits.length - 1; m >= 0; m--) out += B58[digits[m]];
    return out;
  }
  function bytesToBase64(bytes) {
    var bin = "";
    for (var i = 0; i < bytes.length; i++) bin += String.fromCharCode(bytes[i]);
    return btoa(bin);
  }
  function base64ToBytes(s) {
    var bin = atob(s);
    var out = new Uint8Array(bin.length);
    for (var i = 0; i < bin.length; i++) out[i] = bin.charCodeAt(i);
    return out;
  }

  window.NFWallet = {
    __noonfall: true,
    isAvailable: function () { return true; },
    hasExtension: hasExtension,
    publicKey: function () { return state.publicKey; },
    mode: function () { return state.mode; },
    connect: function (asGuest) { return spawn(function () { return connect(!!asGuest); }); },
    signMessage: function (text) { return spawn(function () { return signMessage(String(text)); }); },
    signAndSend: function (transactionBase64) { return spawn(function () { return signAndSend(String(transactionBase64)); }); },
    poll: function (id) {
      var slot = state.pending.get(id);
      if (!slot) return JSON.stringify({ done: true, error: "unknown call id" });
      if (!slot.done) return JSON.stringify({ done: false });
      state.pending.delete(id);
      return JSON.stringify({ done: true, value: slot.value, error: slot.error });
    },
  };
})();
"""
