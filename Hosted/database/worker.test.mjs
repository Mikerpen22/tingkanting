// Run: node --test Hosted/database/worker.test.mjs
import assert from "node:assert/strict";
import crypto from "node:crypto";
import { readFileSync } from "node:fs";
import { DatabaseSync } from "node:sqlite";
import { test } from "node:test";
import service from "./worker.js";

// Cloudflare has this in crypto.subtle, and Node in crypto.
globalThis.crypto.subtle.timingSafeEqual = (one, other) => crypto.timingSafeEqual(new Uint8Array(one), new Uint8Array(other));

/** Real SQLite with our real schema, behind the few calls of D1 that we use. */
function database() {
  const sqlite = new DatabaseSync(":memory:");
  sqlite.exec(readFileSync(new URL("schema.sql", import.meta.url), "utf8"));
  const prepare = (sql, values = []) => ({ bind: (...bound) => prepare(sql, bound), run: () => ({ results: sqlite.prepare(sql).all(...values) }) });
  const batch = async (statements) => {
    sqlite.exec("BEGIN");
    try {
      const answers = statements.map((statement) => statement.run());
      sqlite.exec("COMMIT");
      return answers;
    } catch (error) {
      sqlite.exec("ROLLBACK");
      throw error;
    }
  };
  return { prepare, batch, sqlite };
}

const today = new Date(Date.now() + 8 * 3600_000).toISOString().slice(0, 10);
const incident = {
  id: "kham-1", company: "寬宏售票", organisationID: null, date: `${today}T00:00:00+08:00`, summary: "會員資料外洩。",
  exposed: ["name", "phone"], deniesLeak: false, source: "https://www.ithome.com.tw/news/1",
};
const filing = { id: "2412-1", filed: today, company: "中華電", original: { 公司代號: "2412", 說明: "一\n二" } };
const nothing = { incidents: [], filings: [], proposals: [] };

const ask = (db, options = {}, key = "k") =>
  service.fetch(new Request("https://x", { headers: { authorization: `Bearer ${key}` }, ...options }), { KEY: "k", DATABASE: db });
const save = (db, found) => ask(db, { method: "POST", body: JSON.stringify({ ...nothing, ...found }) }).then((answer) => answer.json());

test("gives back exactly what was saved", async () => {
  const db = database();
  await save(db, { incidents: [incident], filings: [filing], proposals: [{ file: "a.json", content: "{}", verdict: "published" }] });
  assert.deepEqual(await (await ask(db)).json(), {
    incidents: [incident], filings: [filing.original], withdrawn: [], final: [], proposals: { "a.json": { content: "{}", verdict: "published" } },
  });
});

test("a correction replaces the incident and keeps the earlier version", async () => {
  const db = database();
  await save(db, { incidents: [incident] });
  const { incidents } = await save(db, { incidents: [{ ...incident, summary: "更正。", deniesLeak: true }] });
  assert.deepEqual(incidents, [{ ...incident, summary: "更正。", deniesLeak: true }]);
  assert.equal(JSON.parse(db.sqlite.prepare("SELECT before FROM history").get().before).summary, incident.summary);
});

test("saves all of it or none of it", async () => {
  const db = database();
  await assert.rejects(save(db, { incidents: [incident], filings: [{ ...filing, filed: "昨天" }] }));
  assert.deepEqual((await (await ask(db)).json()).incidents, []);
});

test("saving the same filing twice keeps the first", async () => {
  const db = database();
  await save(db, { filings: [filing] });
  assert.deepEqual((await save(db, { filings: [{ ...filing, original: {} }] })).filings, [filing.original]);
});

test("an incident can be taken back but never deleted", async () => {
  const db = database();
  await save(db, { incidents: [incident] });
  db.sqlite.exec("INSERT INTO withdrawals (id, why) VALUES ('kham-1', '弄錯公司')");
  assert.deepEqual((await (await ask(db)).json()).withdrawn, ["kham-1"]);
  assert.throws(() => db.sqlite.exec("DELETE FROM incidents"), /withdrawals/);
});

test("remembers what the owner changed by hand", async () => {
  const db = database();
  await save(db, { incidents: [incident] });
  db.sqlite.exec("UPDATE incidents SET summary = '手動更正。', final = 1 WHERE id = 'kham-1'");
  const { incidents, final } = await (await ask(db)).json();
  assert.deepEqual([incidents[0].summary, final], ["手動更正。", ["kham-1"]]);
});

test("turns away everyone without the key", async () => {
  const db = { batch: () => assert.fail("reached the database") };
  assert.equal((await ask(db, {}, "wrong")).status, 401);
  assert.equal((await service.fetch(new Request("https://x"), { KEY: undefined, DATABASE: db })).status, 401);
});
