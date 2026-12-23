// Run: node --test Hosted/clock/worker.test.mjs
import assert from "node:assert/strict";
import { test } from "node:test";
import clock from "./worker.js";

test("starts a refresh of main with its key", async () => {
  const sent = [];
  globalThis.fetch = async (url, { method, headers, body }) => {
    sent.push([method, new URL(url).pathname, headers.authorization, JSON.parse(body)]);
    return new Response(null, { status: 204 });
  };
  await clock.scheduled({}, { GITHUB_TOKEN: "t" });
  assert.deepEqual(sent, [["POST", "/repos/Mikerpen22/tingkanting/actions/workflows/refresh.yml/dispatches", "Bearer t", { ref: "main" }]]);
});

test("starts one for the database too", async () => {
  let started = 0;
  globalThis.fetch = async () => { started += 1; return new Response(null, { status: 204 }); };
  assert.equal((await clock.fetch(new Request("https://clock/"), { GITHUB_TOKEN: "t" })).status, 204);
  assert.equal(started, 1);
});

test("counts as failed when GitHub refuses", async () => {
  globalThis.fetch = async () => new Response(null, { status: 401 });
  await assert.rejects(clock.scheduled({}, { GITHUB_TOKEN: "t" }), /401/);
  await assert.rejects(clock.fetch(new Request("https://clock/"), { GITHUB_TOKEN: "t" }), /401/);
});
