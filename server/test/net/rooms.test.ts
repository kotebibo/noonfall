// Room lifecycle: codes, slots, tokens, kits, the host, and expiry (contracts C4 and C5).

import assert from "node:assert/strict";
import { test } from "node:test";
import { ENDED_KEEP_MS, LOBBY_IDLE_MS, lobbyPlayers, MAX_SLOTS, RoomError, Rooms, roomView } from "../../src/net/rooms.ts";

function setup() {
  const clock = { time: 0 };
  return { clock, rooms: new Rooms(() => clock.time) };
}

const refused = (status: number) => (err: unknown) => err instanceof RoomError && err.status === status;

test("creating a room gives a four-letter code, slot 0, a token and the host role", () => {
  const { rooms } = setup();
  const { room, player } = rooms.create("Ana");
  assert.match(room.code, /^[A-HJ-NP-Z]{4}$/);
  assert.equal(room.state, "lobby");
  assert.equal(room.host, player);
  assert.equal(room.runId, null);
  assert.deepEqual(lobbyPlayers(room), [{ slot: 0, name: "Ana", kit: "vanguard", ready: false }]);
  assert.match(player.token, /^[0-9a-f]{32}$/);
  assert.equal(rooms.get(room.code.toLowerCase()), room, "codes are not case sensitive");
});

test("codes and tokens do not repeat", () => {
  const { rooms } = setup();
  const made = Array.from({ length: 200 }, () => rooms.create("x"));
  assert.equal(new Set(made.map((m) => m.room.code)).size, 200);
  assert.equal(new Set(made.map((m) => m.player.token)).size, 200);
  assert.equal(rooms.size, 200);
});

test("up to five players join, each in the next slot with their own token", () => {
  const { rooms } = setup();
  const { room, player: host } = rooms.create("Ana");
  const joined = ["Ben", "Cy", "Di", "Eli"].map((name) => rooms.join(room.code, name).player);
  assert.deepEqual(
    joined.map((p) => p.slot),
    [1, 2, 3, 4],
  );
  assert.equal(room.players.length, MAX_SLOTS);
  assert.equal(new Set([host, ...joined].map((p) => p.token)).size, MAX_SLOTS);
  assert.throws(() => rooms.join(room.code, "Fay"), refused(409));
  assert.throws(() => rooms.join("ZZZZ", "Fay"), refused(404));
});

test("the room view never shows a token", () => {
  const { rooms } = setup();
  const { room, player } = rooms.create("Ana");
  rooms.join(room.code, "Ben");
  const view = roomView(room);
  assert.deepEqual(view, {
    code: room.code,
    state: "lobby",
    rift: 0,
    players: [
      { slot: 0, name: "Ana", kit: "vanguard", ready: false },
      { slot: 1, name: "Ben", kit: "vanguard", ready: false },
    ],
    host: 0,
    runId: null,
  });
  assert.ok(!JSON.stringify(view).includes(player.token));
});

test("a token opens only its own player in its own room", () => {
  const { rooms } = setup();
  const a = rooms.create("Ana");
  const b = rooms.create("Ben");
  assert.equal(rooms.authenticate(a.room.code, a.player.token)?.player, a.player);
  assert.equal(rooms.authenticate(a.room.code, b.player.token), undefined);
  assert.equal(rooms.authenticate("ZZZZ", a.player.token), undefined);
  assert.equal(rooms.authenticate(a.room.code, ""), undefined);
});

test("names are trimmed, stripped of control characters, cut to 16 and never empty", () => {
  const { rooms } = setup();
  const name = (given: unknown) => rooms.create(given).player.name;
  assert.equal(name("  Ana \n"), "Ana");
  assert.equal(name("a\u0000b\u001fc"), "abc");
  assert.equal(name("x".repeat(40)), "x".repeat(16));
  assert.equal(name("🗡".repeat(20)), "🗡".repeat(16));
  assert.equal(name("   "), "Delver");
  assert.equal(name(undefined), "Delver");
  assert.throws(() => name(42), refused(400));
});

test("a room is created in a rift that exists", () => {
  const { rooms } = setup();
  assert.equal(rooms.create("Ana", 0).room.rift, 0);
  assert.throws(() => rooms.create("Ana", 99), refused(400));
  assert.throws(() => rooms.create("Ana", "0"), refused(400));
});

test("kit and ready change only in a lobby, and only to a kit that exists", () => {
  const { rooms } = setup();
  const { room, player } = rooms.create("Ana");
  assert.ok(rooms.setKit(room, player, "ranger"));
  assert.ok(!rooms.setKit(room, player, "wizard"));
  assert.ok(!rooms.setKit(room, player, "constructor"), "inherited object keys are not kits");
  assert.ok(rooms.setReady(room, player, true));
  assert.deepEqual(lobbyPlayers(room), [{ slot: 0, name: "Ana", kit: "ranger", ready: true }]);
  rooms.start(room, "0123456789abcdef");
  assert.ok(!rooms.setKit(room, player, "striker"));
  assert.ok(!rooms.setReady(room, player, false));
  assert.equal(player.kit, "ranger");
});

test("lifecycle: lobby, running, ended; nobody joins after the start", () => {
  const { rooms } = setup();
  const { room } = rooms.create("Ana");
  rooms.start(room, "0123456789abcdef");
  assert.equal(room.state, "running");
  assert.equal(room.runId, "0123456789abcdef");
  assert.throws(() => rooms.join(room.code, "Ben"), refused(409));
  rooms.end(room);
  assert.equal(room.state, "ended");
  assert.throws(() => rooms.join(room.code, "Ben"), refused(409));
  assert.equal(roomView(room).runId, "0123456789abcdef");
});

test("leaving a lobby closes the gap in the slots and passes the host role on", () => {
  const { rooms } = setup();
  const { room, player: ana } = rooms.create("Ana");
  const ben = rooms.join(room.code, "Ben").player;
  const cy = rooms.join(room.code, "Cy").player;
  rooms.leave(room, ben);
  assert.deepEqual(
    lobbyPlayers(room).map((p) => [p.slot, p.name]),
    [
      [0, "Ana"],
      [1, "Cy"],
    ],
  );
  assert.equal(room.host, ana);
  rooms.leave(room, ana);
  assert.equal(room.host, cy);
  assert.equal(cy.slot, 0);
  assert.equal(rooms.join(room.code, "Di").player.slot, 1);
  rooms.leave(room, ben);
  assert.equal(room.players.length, 2, "leaving twice changes nothing");
});

test("an empty lobby is forgotten, a started run keeps its slots", () => {
  const { rooms } = setup();
  const solo = rooms.create("Ana");
  rooms.leave(solo.room, solo.player);
  assert.equal(rooms.get(solo.room.code), undefined);

  const { room, player } = rooms.create("Ana");
  rooms.join(room.code, "Ben");
  rooms.start(room, "0123456789abcdef");
  rooms.leave(room, player);
  assert.equal(room.players.length, 2);
});

test("stale rooms expire: idle lobbies and old finished rooms, never a running one", () => {
  const { rooms, clock } = setup();
  const idle = rooms.create("Ana").room;
  const busy = rooms.create("Ben");
  const running = rooms.create("Cy").room;
  const ended = rooms.create("Di").room;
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
