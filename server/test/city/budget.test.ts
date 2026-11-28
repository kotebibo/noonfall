import assert from "node:assert/strict";
import { readFileSync } from "node:fs";
import { test } from "node:test";
import { budgetAudit, type BudgetSheet } from "../../src/city/budget.ts";
import { auditVectors, structuralAudit } from "../../src/city/audit.ts";

test("the structural audit matches every audit.json vector", () => {
  const vectors = auditVectors();
  assert.ok(vectors);
  for (const c of vectors.cases) {
    assert.equal(structuralAudit(c.sheet.items), c.code);
  }
});

test("Budget.audit matches every budget.json vector", () => {
  const vectors = JSON.parse(readFileSync(new URL("../../../docs/vectors/budget.json", import.meta.url), "utf8")) as {
    cases: { name: string; sheet: BudgetSheet; band: number; code: string | null }[];
  };
  for (const c of vectors.cases) {
    assert.equal(budgetAudit(c.sheet, c.band), c.code, c.name);
  }
});
