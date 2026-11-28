// Room lifecycle: codes, slots, tokens, characters, the host, and expiry (contracts C4 and C5).

import assert from "node:assert/strict";
import { test } from "node:test";
import { ENDED_KEEP_MS, LOBBY_IDLE_MS, lobbyPlayers, MAX_SLOTS, RoomError, Rooms, roomView, type JoinRequest } from "../../src/net/rooms.ts";
import { testSheet } from "./helpers.ts";

function setup() {
  const clock = { time: 0 };
  return { clock, rooms: new Rooms(() => clock.time) };
}

const refused = (status: number) => (err: unknown) => err instanceof RoomError && err.status === status;

/** A JoinRequest fixture: Baseline sheet pinned to a numbered wallet and character asset. */
function fixture(id: number, sheetId: string = "vanguard_b1"): JoinRequest {
  return { wallet: `wallet-${id}`, character: `char-${id}-${sheetId}`, sheet: testSheet(sheetId) };
}

test("creating a room gives a four-letter code, slot 0, a token and the host role", () => {
  const { rooms } = setup();
  const { room, player } = rooms.create(fixture(0));
  assert.match(room.code, /^[A-HJ-NP-Z]{4}$/);
  assert.equal(room.state, "lobby");
  assert.equal(room.host, player);
  assert.equal(room.runId, null);
  assert.equal(room.practice, false);
  const [row] = lobbyPlayers(room);
  assert.equal(row.slot, 0);
  assert.equal(row.race, "human");
  assert.equal(row.class, "vanguard");
  assert.equal(row.level, 2);
  assert.equal(row.ready, false);
  assert.match(player.token, /^[0-9a-f]{32}$/);
  assert.equal(rooms.get(room.code.toLowerCase()), room, "codes are not case sensitive");
});

test("codes and tokens do not repeat", () => {
  const { rooms } = setup();
  const made = Array.from({ length: 200 }, (_, i) => rooms.create(fixture(i)));
  assert.equal(new Set(made.map((m) => m.room.code)).size, 200);
  assert.equal(new Set(made.map((m) => m.player.token)).size, 200);
  assert.equal(rooms.size, 200);
});

test("up to five players join, each in the next slot with their own token", () => {
  const { rooms } = setup();
  const { room, player: host } = rooms.create(fixture(0));
  const joined = [1, 2, 3, 4].map((i) => rooms.join(room.code, fixture(i, i % 2 === 0 ? "striker_b1" : "ranger_b1")).player);
  assert.deepEqual(
    joined.map((p) => p.slot),
    [1, 2, 3, 4],
  );
  assert.equal(room.players.length, MAX_SLOTS);
  assert.equal(new Set([host, ...joined].map((p) => p.token)).size, MAX_SLOTS);
  assert.throws(() => rooms.join(room.code, fixture(99)), refused(409));
  assert.throws(() => rooms.join("ZZZZ", fixture(99)), refused(404));
});

test("the same wallet or same character cannot take two slots in one room", () => {
  const { rooms } = setup();
  const { room } = rooms.create(fixture(0));
  assert.throws(() => rooms.join(room.code, { ...fixture(1), wallet: "wallet-0" }), refused(409));
  assert.throws(() => rooms.join(room.code, { ...fixture(1), character: "char-0-vanguard_b1" }), refused(409));
});

test("the room view never shows a token or a wallet", () => {
  const { rooms } = setup();
  const { room, player } = rooms.create(fixture(0));
  rooms.join(room.code, fixture(1));
  const view = roomView(room);
  assert.equal(view.code, room.code);
  assert.equal(view.state, "lobby");
  assert.equal(view.players.length, 2);
  assert.equal(view.host, 0);
  assert.equal(view.runId, null);
  assert.ok(!JSON.stringify(view).includes(player.token));
  assert.ok(!JSON.stringify(view).includes("wallet-0"));
});

test("a token opens only its own player in its own room", () => {
  const { rooms } = setup();
  const a = rooms.create(fixture(0));
  const b = rooms.create(fixture(1));
  assert.equal(rooms.authenticate(a.room.code, a.player.token)?.player, a.player);
  assert.equal(rooms.authenticate(a.room.code, b.player.token), undefined);
  assert.equal(rooms.authenticate("ZZZZ", a.player.token), undefined);
  assert.equal(rooms.authenticate(a.room.code, ""), undefined);
});

test("a room is created in a rift that exists", () => {
  const { rooms } = setup();
  assert.equal(rooms.create(fixture(0), 0).room.rift, 0);
  assert.throws(() => rooms.create(fixture(1), 99), refused(400));
  assert.throws(() => rooms.create(fixture(2), "0"), refused(400));
});

test("ready changes only in a lobby", () => {
  const { rooms } = setup();
  const { room, player } = rooms.create(fixture(0));
  assert.ok(rooms.setReady(room, player, true));
  assert.ok(!rooms.setReady(room, player, true), "a repeat changes nothing, so the lobby is not re-sent");
  const rows = lobbyPlayers(room);
  assert.equal(rows[0].ready, true);
  rooms.start(room, "0123456789abcdef");
  assert.ok(!rooms.setReady(room, player, false));
  assert.equal(player.ready, true);
});

test("lifecycle: lobby, running, ended; nobody joins after the start", () => {
  const { rooms } = setup();
  const { room } = rooms.create(fixture(0));
  rooms.start(room, "0123456789abcdef");
  assert.equal(room.state, "running");
  assert.equal(room.runId, "0123456789abcdef");
  assert.throws(() => rooms.join(room.code, fixture(1)), refused(409));
  rooms.end(room);
  assert.equal(room.state, "ended");
  assert.throws(() => rooms.join(room.code, fixture(1)), refused(409));
  assert.equal(roomView(room).runId, "0123456789abcdef");
});

test("leaving a lobby closes the gap in the slots and passes the host role on", () => {
  const { rooms } = setup();
  const { room, player: a } = rooms.create(fixture(0));
  const b = rooms.join(room.code, fixture(1)).player;
  const c = rooms.join(room.code, fixture(2)).player;
  rooms.leave(room, b);
  assert.deepEqual(
    room.players.map((p) => p.slot),
    [0, 1],
  );
  assert.equal(room.host, a);
  rooms.leave(room, a);
  assert.equal(room.host, c);
  assert.equal(c.slot, 0);
  assert.equal(rooms.join(room.code, fixture(3)).player.slot, 1);
  rooms.leave(room, b);
  assert.equal(room.players.length, 2, "leaving twice changes nothing");
});

test("an empty lobby is forgotten, a started run keeps its slots", () => {
  const { rooms } = setup();
  const solo = rooms.create(fixture(0));
  rooms.leave(solo.room, solo.player);
  assert.equal(rooms.get(solo.room.code), undefined);

  const { room, player } = rooms.create(fixture(10));
  rooms.join(room.code, fixture(11));
  rooms.start(room, "0123456789abcdef");
  rooms.leave(room, player);
  assert.equal(room.players.length, 2);
});

test("stale rooms expire: idle lobbies and old finished rooms, never a running one", () => {
  const { rooms, clock } = setup();
  const idle = rooms.create(fixture(0)).room;
  const busy = rooms.create(fixture(1));
  const running = rooms.create(fixture(2)).room;
  const ended = rooms.create(fixture(3)).room;
  rooms.start(running, "00000000000000aa");
  rooms.start(ended, "00000000000000bb");
  rooms.end(ended);

  clock.time = ENDED_KEEP_MS - 1;
  assert.deepEqual(rooms.sweep(), []);
  clock.time = ENDED_KEEP_MS;
  assert.deepEqual(rooms.sweep(), [ended]);
  assert.equal(rooms.get(ended.code), undefined);

  clock.time = LOBBY_IDLE_MS - 1;
  rooms.setReady(busy.room, busy.player, true);
  clock.time = LOBBY_IDLE_MS;
  assert.deepEqual(rooms.sweep(), [idle]);
  assert.equal(rooms.get(busy.room.code), busy.room, "activity keeps a lobby alive");

  clock.time = 10 * LOBBY_IDLE_MS;
  assert.deepEqual(rooms.sweep(), [busy.room]);
  assert.equal(rooms.get(running.code), running);
  assert.equal(rooms.size, 1);
});

test("a practice room is marked", () => {
  const { rooms } = setup();
  const { room } = rooms.create(fixture(0), 0, true);
  assert.equal(room.practice, true);
  assert.equal(roomView(room).practice, true);
});
