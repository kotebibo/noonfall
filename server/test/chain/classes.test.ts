// T-065: the Mender and the Caster on chain. The class gate (Config.max_class, CR-003) opens
// them without an upgrade; their sheets come from classes.json like every class's; and the
// portrait route serves all 30 race and class pairs the art pipeline draws (C8).

import assert from "node:assert/strict";
import { readFileSync } from "node:fs";
import { join } from "node:path";
import { afterEach, test } from "node:test";
import { config } from "../../src/config.ts";
import { catalogue } from "../../src/chain/catalogue.ts";
import { ChainRefusal } from "../../src/chain/characters.ts";
import { useChain } from "../../src/chain/hooks.ts";
import { MAX_CLASS } from "../../src/chain/layout.ts";
import { character, funded, levelTwo, patch, signAndSend, withServer, world } from "./helpers.ts";

afterEach(() => {
  useChain(undefined);
});

test("classes.json numbers the five classes the program knows, every one playable", () => {
  const cat = catalogue();
  assert.equal(cat.classes.size, MAX_CLASS);
  assert.deepEqual(
    [...cat.classes.values()].sort((a, b) => a.number - b.number).map((c) => [c.number, c.id]),
    [[1, "vanguard"], [2, "striker"], [3, "ranger"], [4, "mender"], [5, "caster"]],
  );
});

test("the Mender and the Caster wait for the gate, then roll, choose and play like any class", async () => {
  const w = world();
  const [a, b] = [funded(w.fake), funded(w.fake)];
  const mender = await character(w, a, "dealt");
  const caster = await character(w, b, "dealt");

  // Milestone 1's gate: three classes. The server refuses before building a doomed transaction.
  assert.equal(await w.svc.maxClass(), 3);
  for (const [asset, cls] of [[mender, "mender"], [caster, "caster"]] as const) {
    await assert.rejects(
      w.svc.classTransaction(asset, { class: cls, name: "Ilse", look: 0 }),
      (err: unknown) => err instanceof ChainRefusal && err.status === 400 && /not open yet/.test(err.message),
    );
  }

  // Milestone 2 raises it to five (set_max_class, the authority's alone).
  await w.svc.setMaxClass(MAX_CLASS);
  assert.equal(await w.svc.maxClass(), MAX_CLASS);
  for (const [asset, owner, cls, name] of [[mender, a, "mender", "Ilse"], [caster, b, "caster", "Orrin"]] as const) {
    const { transaction } = await w.svc.classTransaction(asset, { class: cls, name, look: 2 });
    await signAndSend(w.fake, transaction, owner);
    const view = await w.svc.view(asset);
    assert.equal(view.state, "alive");
    assert.equal(view.class, cls);
    // The sheet is built from the account and classes.json: the class's bound kit is the items.
    const kit = catalogue().classById.get(cls)!.start.map((item) => ({ id: item.id, count: item.count }));
    assert.ok(kit.length > 0, `${cls} has a kit in classes.json`);
    assert.equal(view.sheet.class, cls);
    assert.deepEqual(view.sheet.items, kit);
    assert.match(view.sheetHash, /^[0-9a-f]{64}$/);
  }
  // Different classes, different kits, so different sheets.
  assert.notDeepEqual((await w.svc.view(mender)).sheet.items, (await w.svc.view(caster)).sheet.items);

  // The Mender plays and is written like any class: a level-2 Mender is in band I.
  levelTwo(w.fake, mender);
  const view = await w.svc.checkCharacter(a.publicKey.toBase58(), mender, 1);
  assert.equal(view.level, 2);
});

test("the portrait route serves each of the 30 race and class pairs the art pipeline drew", async () => {
  const w = world();
  await w.svc.setMaxClass(MAX_CLASS);
  const cat = catalogue();
  const owner = funded(w.fake);
  const asset = await character(w, owner, "dealt");
  const { transaction } = await w.svc.classTransaction(asset, { class: "mender", name: "Ilse", look: 0 });
  await signAndSend(w.fake, transaction, owner);
  let pairs = 0;
  await withServer(async (call) => {
    for (const race of cat.races.values()) {
      for (const cls of cat.classes.values()) {
        patch(w.fake, asset, { race: race.number, class: cls.number });
        const file = readFileSync(join(config.gameDir, "assets", "sprites", "ui", `portrait_${race.id}_${cls.id}.png`));
        const reply = await call("GET", `/api/characters/${asset}/portrait.png`);
        assert.equal(reply.status, 200, `${race.id} ${cls.id}`);
        assert.equal(reply.headers.get("content-type"), "image/png");
        assert.ok(reply.bytes.equals(file), `portrait_${race.id}_${cls.id}.png is served as drawn`);
        pairs++;
      }
    }
    // The metadata names the class and points at the portrait.
    patch(w.fake, asset, { race: cat.raceById.get("elf")!.number, class: cat.classById.get("caster")!.number });
    const meta = await call("GET", `/api/characters/${asset}/metadata.json`);
    assert.deepEqual(meta.body.attributes.slice(0, 2), [
      { trait_type: "Race", value: "Elf" },
      { trait_type: "Class", value: "Caster" },
    ]);
    assert.match(meta.body.image, new RegExp(`/api/characters/${asset}/portrait\\.png$`));
  });
  assert.equal(pairs, 30);
});
