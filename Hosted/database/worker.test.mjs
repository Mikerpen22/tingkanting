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
const proposal = { ...incident, proof: ["寬宏售票今天表示，會員的姓名、電話外洩。"] };

const ask = (db, options = {}, key = "k") =>
  service.fetch(new Request("https://x", { headers: { authorization: `Bearer ${key}` }, ...options }), { KEY: "k", PROPOSAL_KEY: "p", DATABASE: db });

/** Sends proposals as the morning task does. Returns the answer, and how many refreshes it started. */
async function propose(db, proposals, { key = "p", method = "POST" } = {}) {
  let refreshes = 0;
  const env = { KEY: "k", PROPOSAL_KEY: "p", DATABASE: db, CLOCK: { fetch: async () => { refreshes += 1; } } };
  const body = method === "POST" ? JSON.stringify(proposals) : undefined;
  const answer = await service.fetch(new Request("https://x/proposals", { method, body, headers: { authorization: `Bearer ${key}` } }), env, { waitUntil: () => {} });
  return { status: answer.status, waiting: answer.ok ? (await answer.json()).waiting : undefined, refreshes };
}
const save = (db, found) => ask(db, { method: "POST", body: JSON.stringify({ ...nothing, ...found }) }).then((answer) => answer.json());

test("gives back exactly what was saved", async () => {
  const db = database();
  const saved = await save(db, { incidents: [incident], filings: [filing] });
  assert.deepEqual(await (await ask(db)).json(), {
    incidents: [incident], filings: [filing.original], withdrawn: [], final: [], proposals: {}, checked: saved.checked,
  });
});

test("a proposal waits until it's judged, and starts a refresh only when it's new", async () => {
  const db = database();
  const name = `${today}/kham-1`;
  assert.deepEqual(await propose(db, [proposal]), { status: 200, waiting: [name], refreshes: 1 });
  const { proposals, incidents } = await (await ask(db)).json();
  assert.deepEqual([JSON.parse(proposals[name].content), proposals[name].verdict, incidents], [proposal, "waiting", []]);
  await save(db, { proposals: [{ name, verdict: "published" }] });
  assert.deepEqual(await propose(db, [proposal]), { status: 200, waiting: [], refreshes: 0 });
  assert.equal((await (await ask(db)).json()).proposals[name].verdict, "published");
});

test("nobody can change a proposal once it's in", async () => {
  const db = database();
  await propose(db, [proposal]);
  const before = (await (await ask(db)).json()).proposals;
  assert.deepEqual(await propose(db, [{ ...proposal, summary: "換掉。" }]), { status: 200, waiting: [], refreshes: 0 });
  assert.deepEqual((await (await ask(db)).json()).proposals, before);
});

test("takes 20 proposals a day and no more, however they're sent", async () => {
  const db = database();
  const many = Array.from({ length: 21 }, (_, number) => ({ ...proposal, id: `kham-${number}` }));
  await assert.rejects(propose(db, many), /20 proposals/);
  assert.equal((await propose(db, many.slice(0, 20))).waiting.length, 20);
  await assert.rejects(propose(db, many.slice(20)), /20 proposals/);
  assert.deepEqual(await propose(db, many.slice(0, 20)), { status: 200, waiting: [], refreshes: 0 });
});

test("a quiet day is remembered and starts nothing", async () => {
  const db = database();
  db.sqlite.exec("UPDATE last_check SET at = '2026-01-01 00:00:00'");
  assert.deepEqual(await propose(db, []), { status: 200, waiting: [], refreshes: 0 });
  const { checked } = await (await ask(db)).json();
  assert.ok(Math.abs(Date.now() - Date.parse(checked)) < 60_000);
});

test("the morning task's key only proposes, and the data job's key doesn't", async () => {
  const db = { batch: () => assert.fail("reached the database") };
  assert.equal((await ask(db, {}, "p")).status, 401);
  assert.equal((await propose(db, [proposal], { key: "k" })).status, 401);
  assert.equal((await propose(db, [], { method: "GET" })).status, 405);
});

test("takes nothing that isn't a short list of named proposals", async () => {
  const db = { batch: () => assert.fail("reached the database") };
  const unusable = [proposal, null, [null], [{}], [{ id: "../x" }], [{ id: 1234 }], [{ ...proposal, summary: "長".repeat(4_000) }]];
  for (const proposals of unusable) assert.equal((await propose(db, proposals)).status, 400);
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
  // A refresh that began before the change saves what it judged by then.
  const { incidents, final } = await save(db, { incidents: [incident] });
  assert.deepEqual([incidents[0].summary, final], ["手動更正。", ["kham-1"]]);
});

test("turns away everyone without the key", async () => {
  const db = { batch: () => assert.fail("reached the database") };
  assert.equal((await ask(db, {}, "wrong")).status, 401);
  assert.equal((await service.fetch(new Request("https://x"), { KEY: undefined, DATABASE: db })).status, 401);
});
