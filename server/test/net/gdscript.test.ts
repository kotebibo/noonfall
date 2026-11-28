// Runs the net lane's GDScript tests (game/net/tests/net_tests.gd) in headless Godot: the
// protocol's byte strings, shared with protocol.test.ts, and LockstepClient's stepping rules.
// Skipped without Godot: set GODOT_BIN to the Godot 4.7.2 console binary.

import assert from "node:assert/strict";
import { spawnSync } from "node:child_process";
import { readFileSync } from "node:fs";
import { join } from "node:path";
import { test } from "node:test";
import { config } from "../../src/config.ts";
import { godotAvailable } from "../../src/net/verify.ts";

const skip = godotAvailable() ? false : `Godot cannot be started at ${config.godotBin}; set GODOT_BIN to run the GDScript tests`;

/** A `-s` script sees class_name scripts only through the class cache, which an import refreshes. */
function ensureClassCache(): void {
  let cache = "";
  try {
    cache = readFileSync(join(config.gameDir, ".godot", "global_script_class_cache.cfg"), "utf8");
  } catch {
    // no cache yet
  }
  if (cache.includes('"LockstepClient"') && cache.includes('"NetProtocol"') && cache.includes('"InputLag"')) return;
  spawnSync(config.godotBin, ["--headless", "--path", config.gameDir, "--import"], { stdio: "ignore", timeout: 120_000 });
}

test("game/net/tests/net_tests.gd passes", { skip }, () => {
  ensureClassCache();
  const run = spawnSync(config.godotBin, ["--headless", "--path", config.gameDir, "-s", "res://net/tests/net_tests.gd"], { encoding: "utf8", timeout: 120_000 });
  assert.equal(run.status, 0, `${run.stdout}\n${run.stderr}`);
  assert.match(run.stdout, /ALL NET TESTS PASSED/);
  assert.doesNotMatch(run.stderr, /SCRIPT ERROR|Parse Error/, run.stderr);
});
