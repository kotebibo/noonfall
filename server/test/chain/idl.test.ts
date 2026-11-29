// Holds the server's declarations of the program (server/src/chain/layout.ts and
// instructions.ts) against the program's own IDL, target/idl/noonfall.json, which the chain lane
// commits with every program change. A mismatch here is a transaction the program would refuse,
// or an account the server would misread.
//
// The server declares every build at once (ProgramFeatures: the class gate of CR-003, the
// treasury of CR-006, the Core asset of CR-008, milestone 2's Bell and Character v2), so the build an IDL describes is read from the
// IDL itself and that build's declarations must equal it exactly. What the server declares ahead
// of the IDL (a C6 amendment the program has not landed yet) must be appended after what the IDL
// has, which is what lets one server read the accounts of every build. The core-asset build's IDL
// (target/idl/noonfall-core-asset.json, T-036) is checked the same way once it is committed.

import assert from "node:assert/strict";
import { existsSync, readFileSync } from "node:fs";
import { test } from "node:test";
import { instructionsFor } from "../../src/chain/instructions.ts";
import { ALL_FEATURES, IDL_FEATURES, SERVER_ONLY_TYPES, accountDiscriminator, instructionDiscriminator, typesFor, type BorshType, type ProgramFeatures } from "../../src/chain/layout.ts";

interface IdlAccount { name: string; writable?: boolean; signer?: boolean; optional?: boolean }
interface IdlInstruction { name: string; discriminator: number[]; accounts: IdlAccount[]; args: { name: string; type: unknown }[] }
interface IdlType { name: string; type: { kind: string; fields?: { name: string; type: unknown }[] } }
interface Idl {
  address: string;
  instructions: IdlInstruction[];
  accounts: { name: string; discriminator: number[] }[];
  types: IdlType[];
  errors?: { code: number; name: string }[];
}

/** The IDL's spelling of a type, in the server's (`{defined: {name}}` becomes `{defined: name}`). */
function normal(type: unknown): BorshType {
  if (typeof type === "string") return type as BorshType;
  const t = type as Record<string, unknown>;
  if ("defined" in t) return { defined: typeof t.defined === "string" ? t.defined : (t.defined as { name: string }).name };
  if ("array" in t) {
    const [inner, n] = t.array as [unknown, number];
    return { array: [normal(inner), n] };
  }
  if ("vec" in t) return { vec: normal(t.vec) };
  if ("option" in t) return { option: normal(t.option) };
  throw new Error(`unknown IDL type ${JSON.stringify(type)}`);
}

/** The build an IDL describes, from what it has. */
function featuresOf(idl: Idl, coreAsset: boolean): ProgramFeatures {
  const config = idl.types.find((t) => t.name === "Config")?.type.fields ?? [];
  return {
    classGate: idl.instructions.some((i) => i.name === "set_max_class"),
    treasury: config.some((f) => f.name === "treasury"),
    coreAsset,
    m2: idl.instructions.some((i) => i.name === "commit_bell"),
  };
}

const fields = (list: { name: string; type: BorshType }[]) => list.map((f) => ({ name: f.name, type: f.type }));

function checkIdl(label: string, file: URL, coreAsset: boolean): void {
  if (!existsSync(file)) {
    test(`${label}: not committed yet`, { skip: "the core-asset build's IDL arrives with T-036" }, () => {});
    return;
  }
  const idl = JSON.parse(readFileSync(file, "utf8")) as Idl;
  const features = featuresOf(idl, coreAsset);
  const instructions = instructionsFor(features);
  const types = typesFor(features);

  test(`${label}: the build it describes is the one the server builds for by default`, () => {
    // When a C6 amendment lands in the IDL (T-022's treasury), IDL_FEATURES in layout.ts follows it.
    assert.deepEqual(features, { ...IDL_FEATURES, coreAsset }, `the IDL describes ${JSON.stringify(features)}`);
  });

  for (const def of Object.values(instructions)) {
    test(`${label}: instruction ${def.name} matches the IDL`, () => {
      const found = idl.instructions.find((i) => i.name === def.name);
      assert.ok(found, "instruction exists in the IDL");
      assert.deepEqual([...instructionDiscriminator(def.name)], found.discriminator, "discriminator");
      const theirs = found.accounts.map((a) => ({ name: a.name, writable: !!a.writable, signer: !!a.signer, optional: !!a.optional }));
      const ours = def.accounts.map((a) => ({ name: a.name, writable: a.writable, signer: a.signer, optional: !!a.optional }));
      assert.deepEqual(ours, theirs, "accounts, in order, with their flags");
      assert.deepEqual(fields(def.args), found.args.map((a) => ({ name: a.name, type: normal(a.type) })), "arguments");
    });
  }

  test(`${label}: every instruction of the IDL is declared`, () => {
    assert.deepEqual(idl.instructions.map((i) => i.name).filter((n) => !instructions[n]), []);
  });

  // CharacterV2 (bytes 440 to 599 of a v2 Character) is read by offset in the program, so the IDL
  // has no type for it; programs/noonfall/tests/characters.rs holds its offsets.
  for (const [name, list] of Object.entries(types).filter(([n]) => !SERVER_ONLY_TYPES.has(n))) {
    test(`${label}: type ${name} matches the IDL`, () => {
      const found = idl.types.find((t) => t.name === name);
      assert.ok(found, "type exists in the IDL");
      assert.equal(found.type.kind, "struct");
      assert.deepEqual(fields(list), found.type.fields!.map((f) => ({ name: f.name, type: normal(f.type) })), "fields, in order, with their types");
    });
  }

  test(`${label}: what the server declares ahead of the IDL is appended after it`, () => {
    for (const [name, list] of Object.entries(typesFor(ALL_FEATURES)).filter(([n]) => !SERVER_ONLY_TYPES.has(n))) {
      const theirs = idl.types.find((t) => t.name === name)!.type.fields!.map((f) => ({ name: f.name, type: normal(f.type) }));
      assert.deepEqual(fields(list).slice(0, theirs.length), theirs, `${name}: the IDL's fields come first`);
    }
    for (const [name, def] of Object.entries(instructionsFor({ ...ALL_FEATURES, coreAsset }))) {
      const found = idl.instructions.find((i) => i.name === name);
      if (!found) continue;
      assert.deepEqual(fields(def.args).slice(0, found.args.length).map((a) => a.name), found.args.map((a) => a.name), `${name}: the IDL's arguments come first`);
      assert.deepEqual(def.accounts.slice(0, found.accounts.length).map((a) => a.name).filter((n) => n !== "signer" && n !== "authority"),
        found.accounts.map((a) => a.name).filter((n) => n !== "signer" && n !== "authority"), `${name}: the IDL's accounts come first`);
    }
  });

  test(`${label}: account discriminators are Anchor's`, () => {
    for (const account of idl.accounts) assert.deepEqual([...accountDiscriminator(account.name)], account.discriminator, account.name);
  });
}

checkIdl("noonfall.json", new URL("../../../target/idl/noonfall.json", import.meta.url), false);
checkIdl("noonfall-core-asset.json", new URL("../../../target/idl/noonfall-core-asset.json", import.meta.url), true);
