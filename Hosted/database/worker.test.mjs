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

test("an empty database returns empty lists and an empty proposals object", async () => {
  const response = await ask(database());
  assert.equal(response.headers.get("content-type"), "application/json");
  assert.deepEqual(await response.json(), { incidents: [], filings: [], withdrawn: [], final: [], proposals: {} });
});

test("preserves booleans, nulls, escaping, and order without parsing in JS", async () => {
  const db = database();
  const second = { ...incident, id: "kham-2", organisationID: "cathaybk", exposed: [], deniesLeak: true };
  await save(db, {
    incidents: [incident, second],
    filings: [
      { ...filing, id: "1000-1", original: { 公司代號: "1000", 說明: "a\"b\\c\nd" } },
      { ...filing, id: "9000-1", original: { 公司代號: "9000", 說明: "中文" } },
    ],
    proposals: [{ file: '2026-12-23/"weird"\\a.json', content: '{"a":"x\\ny"}', verdict: 'bad "quote"' }],
  });
  db.sqlite.exec("INSERT INTO withdrawals (id, why) VALUES ('z-1', 'x'), ('a-1', 'y')");
  const data = await (await ask(db)).json();
  assert.strictEqual(data.incidents[0].deniesLeak, false);
  assert.strictEqual(data.incidents[0].organisationID, null);
  assert.strictEqual(data.incidents[1].deniesLeak, true);
  assert.strictEqual(data.incidents[1].organisationID, "cathaybk");
  assert.deepEqual(data.filings.map((row) => row.公司代號), ["9000", "1000"]);
  assert.deepEqual(data.withdrawn, ["a-1", "z-1"]);
  assert.deepEqual(data.proposals, { '2026-12-23/"weird"\\a.json': { content: '{"a":"x\\ny"}', verdict: 'bad "quote"' } });
});

test("splits lists over 1 MB across chunks so every D1 value stays under 1 MB", async () => {
  const db = database();
  // 260 rows * ~5 KB = ~1.3 MB total, well over D1's 1 MB per-value limit.
  const bulk = Array.from({ length: 260 }, (_, index) => {
    const id = `${String(index).padStart(4, "0")}-1`;
    return { id, filed: today, company: "測試", original: { 公司代號: id, 說明: `${index}:${"中".repeat(1650)}` } };
  });
  await save(db, { filings: bulk });

  let maxBytes = 0;
  let maxChunks = 0;
  const checked = {
    prepare: db.prepare,
    batch: async (statements) => {
      const answers = await db.batch(statements);
      for (const { results } of answers) {
        maxChunks = Math.max(maxChunks, results.length);
        for (const row of results) {
          for (const value of Object.values(row)) {
            if (typeof value === "string") maxBytes = Math.max(maxBytes, Buffer.byteLength(value, "utf8"));
          }
        }
      }
      return answers;
    },
  };
  const data = await (await ask(checked)).json();
  assert.equal(data.filings.length, bulk.length);
  assert.deepEqual(data.filings.map((row) => row.公司代號), bulk.map((row) => row.id).reverse());
  assert.ok(maxChunks > 1, `expected multiple chunks, got ${maxChunks}`);
  assert.ok(maxBytes < 1_000_000, `value reached ${maxBytes} bytes`);
});

test("a POST never overwrites a final incident and skips history when nothing changed", async () => {
  const db = database();
  await save(db, { incidents: [incident] });
  await save(db, { incidents: [incident] });
  assert.equal(db.sqlite.prepare("SELECT count(*) AS n FROM history").get().n, 0);

  db.sqlite.exec("UPDATE incidents SET summary = '手動更正。', final = 1 WHERE id = 'kham-1'");
  const before = db.sqlite.prepare("SELECT count(*) AS n FROM history").get().n;
  const { incidents } = await save(db, { incidents: [{ ...incident, summary: "企圖蓋掉。", deniesLeak: true }] });
  assert.equal(incidents[0].summary, "手動更正。");
  assert.equal(incidents[0].deniesLeak, false);
  assert.equal(db.sqlite.prepare("SELECT count(*) AS n FROM history").get().n, before);
});

test("rejects a POST body with missing or non-array lists with 400", async () => {
  const db = { batch: () => assert.fail("reached the database") };
  for (const body of ["{", "null", "[]", JSON.stringify({ incidents: [], filings: [] }), JSON.stringify({ incidents: {}, filings: [], proposals: [] })]) {
    assert.equal((await ask(db, { method: "POST", body })).status, 400, body);
  }
});
