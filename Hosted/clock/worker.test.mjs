// Run: node --test Hosted/clock/worker.test.mjs
import assert from "node:assert/strict";
import { test } from "node:test";
import clock from "./worker.js";

const NOW = Date.parse("2026-12-23T09:20:00Z");

/** Fires the clock once against a pretend GitHub. */
async function fire({ lastWorked, status = 200 }) {
  const started = [], emails = [];
  globalThis.fetch = async (url, { method, body }) => {
    if (method === "POST" && status === 200) started.push(JSON.parse(body).ref);
    return Response.json({ workflow_runs: [{ updated_at: lastWorked }] }, { status });
  };
  const env = { GITHUB_TOKEN: "t", ALERT_FROM: "a@b.c", ALERT_TO: "d@e.f", EMAIL: { send: async (email) => emails.push(email) } };
  const failed = await clock.scheduled({ scheduledTime: NOW }, env).then(() => false, () => true);
  return { started, emails: emails.length, failed };
}

test("starts a refresh and stays quiet while the data is fresh", async () => {
  assert.deepEqual(await fire({ lastWorked: "2026-12-23T05:20:00Z" }), { started: ["main"], emails: 0, failed: false });
});

test("still starts a refresh, and says so, when none has worked since this time yesterday", async () => {
  assert.deepEqual(await fire({ lastWorked: "2026-12-22T09:22:00Z" }), { started: ["main"], emails: 1, failed: true });
});

test("says so when GitHub refuses", async () => {
  assert.deepEqual(await fire({ lastWorked: "2026-12-23T05:20:00Z", status: 401 }), { started: [], emails: 1, failed: true });
});
