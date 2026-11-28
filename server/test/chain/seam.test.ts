// The chain hooks behind the net lane's own server (index.ts, createApp), with nothing injected
// into the net seam: the default seam of server/src/net/descent.ts finds the hooks, and a room
// takes only a character its session's wallet owns and can play.

import assert from "node:assert/strict";
import type { AddressInfo } from "node:net";
import { afterEach, test } from "node:test";
import { useChain } from "../../src/chain/hooks.ts";
import { createApp } from "../../src/index.ts";
import { tempDir } from "../net/helpers.ts";
import { character, funded, patch, signIn, world } from "./helpers.ts";

afterEach(() => {
  useChain(undefined);
});

test("rooms through createApp: a session, an owned living character, and the refusals of C5", async () => {
  const w = world();
  const owner = funded(w.fake);
  const stranger = funded(w.fake);
  const mine = await character(w, owner, "alive", "vanguard", "Brannoc");
  const theirs = await character(w, stranger, "alive", "ranger", "Wren");
  const app = createApp({ dataDir: tempDir(), roomsPerMinute: 0 });
  await new Promise<void>((done) => app.server.listen(0, "127.0.0.1", done));
  const base = `http://127.0.0.1:${(app.server.address() as AddressInfo).port}`;
  const post = async (path: string, body: unknown, session?: string) => {
    const response = await fetch(base + path, {
      method: "POST",
      headers: { "content-type": "application/json", ...(session ? { authorization: `Bearer ${session}` } : {}) },
      body: JSON.stringify(body),
    });
    return { status: response.status, body: await response.json() };
  };
  try {
    const session = (await post("/api/session", signIn(owner))).body.session as string;
    assert.match(session, /^[0-9a-f]{64}$/);
    assert.equal((await post("/api/rooms", { rift: 2, character: mine })).status, 401, "no session");
    assert.equal((await post("/api/rooms", { rift: 2, character: theirs }, session)).status, 403, "another wallet's character");
    const room = await post("/api/rooms", { rift: 2, character: mine }, session);
    assert.equal(room.status, 201);
    assert.match(room.body.code, /^[A-Z0-9]{4}$/);
    const lobby = await (await fetch(`${base}/api/rooms/${room.body.code}`)).json();
    assert.equal(lobby.players[0].character, mine);

    // A character in a descent or fallen cannot be seated.
    patch(w.fake, mine, { state: 4 });
    assert.equal((await post("/api/rooms", { rift: 2, character: mine }, session)).status, 409);

    // The chain routes are reached through index.ts as well.
    const wallet = await (await fetch(`${base}/api/wallets/${owner.publicKey.toBase58()}`)).json();
    assert.deepEqual(wallet.characters, [mine]);
    const view = await (await fetch(`${base}/api/characters/${theirs}`)).json();
    assert.equal(view.name, "Wren");
  } finally {
    await app.close();
  }
});
