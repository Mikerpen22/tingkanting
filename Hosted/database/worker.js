/**
 * The only way to the database. The data job reads what we know with GET, and saves what it found with POST.
 * The morning task has a key of its own, which only takes proposals. Phones never come here, so a flood of requests
 * can't reach them.
 */
const READ = {
  incidents: `SELECT id, company, organisation AS organisationID, date, summary, exposed, denies_leak AS deniesLeak, source
    FROM incidents WHERE date > date('now', '-121 days')`,
  filings: "SELECT original FROM filings WHERE filed > date('now', '-90 days') ORDER BY id DESC",
  withdrawn: "SELECT id FROM withdrawals ORDER BY id",
  final: "SELECT id FROM incidents WHERE final = 1",
  proposals: "SELECT name, content, verdict FROM proposals WHERE at > datetime('now', '-7 days')",
  checked: "SELECT strftime('%Y-%m-%dT%H:%M:%SZ', max(at)) AS at FROM checks",
};

const WRITE = {
  incidents: `INSERT INTO incidents (id, company, organisation, date, summary, exposed, denies_leak, source)
    SELECT value->>'id', value->>'company', value->>'organisationID', value->>'date', value->>'summary', value->'exposed', value->>'deniesLeak', value->>'source'
    FROM json_each(?) WHERE true
    ON CONFLICT (id) DO UPDATE SET company = excluded.company, organisation = excluded.organisation, date = excluded.date,
      summary = excluded.summary, exposed = excluded.exposed, denies_leak = excluded.denies_leak, source = excluded.source`,
  filings: `INSERT INTO filings
    SELECT value->>'id', value->>'filed', value->>'company', value->'original' FROM json_each(?) WHERE true
    ON CONFLICT (id) DO NOTHING`,
  // Only on the text that was judged. A newer one may have come in since.
  proposals: `UPDATE proposals SET verdict = judged.value->>'verdict' FROM json_each(?) AS judged
    WHERE name = judged.value->>'name' AND content = judged.value->>'content'`,
};

// The same proposal again changes nothing. A different one under the same name has to prove itself again.
const PROPOSE = `INSERT INTO proposals (name, content, verdict)
  SELECT date('now', '+8 hours') || '/' || (value->>'id'), value, 'waiting' FROM json_each(?) WHERE true
  ON CONFLICT (name) DO UPDATE SET content = excluded.content, verdict = 'waiting', at = datetime('now') WHERE content != excluded.content
  RETURNING name`;
const MOST_PROPOSALS = 20;
const LARGEST_PROPOSAL = 16_000;

async function read(database) {
  const names = Object.keys(READ);
  const answers = await database.batch(names.map((name) => database.prepare(READ[name])));
  const { incidents, filings, withdrawn, final, proposals, checked } = Object.fromEntries(names.map((name, index) => [name, answers[index].results]));
  return {
    incidents: incidents.map((row) => ({ ...row, exposed: JSON.parse(row.exposed), deniesLeak: row.deniesLeak === 1 })),
    filings: filings.map((row) => JSON.parse(row.original)),
    withdrawn: withdrawn.map((row) => row.id),
    final: final.map((row) => row.id),
    proposals: Object.fromEntries(proposals.map(({ name, ...rest }) => [name, rest])),
    checked: checked[0].at,
  };
}

/** Saves what the morning task found, and starts a refresh if any of it is new. claims.py decides what goes out. */
async function propose(request, { DATABASE, CLOCK }, context) {
  if (request.method !== "POST") return new Response(null, { status: 405 });
  const proposals = await request.json().catch(() => null);
  const isUsable = Array.isArray(proposals) && proposals.length <= MOST_PROPOSALS
    && proposals.every((one) => /^[A-Za-z0-9-]{3,60}$/.test(one?.id ?? "") && JSON.stringify(one).length <= LARGEST_PROPOSAL);
  if (!isUsable) return new Response(null, { status: 400 });
  const [{ results }] = await DATABASE.batch([
    DATABASE.prepare(PROPOSE).bind(JSON.stringify(proposals)),
    DATABASE.prepare("INSERT INTO checks DEFAULT VALUES"),
  ]);
  // They're saved, so if this fails the next refresh on the clock takes them.
  if (results.length) context.waitUntil(CLOCK.fetch("https://clock/"));
  return Response.json({ waiting: results.map((row) => row.name) });
}

/** Compares fingerprints, so the time it takes says nothing about the key. */
async function isKey(given, key) {
  const [one, other] = await Promise.all([given ?? "", `Bearer ${key}`].map((text) => crypto.subtle.digest("SHA-256", new TextEncoder().encode(text))));
  return crypto.subtle.timingSafeEqual(one, other);
}

export default {
  async fetch(request, env, context) {
    const { KEY, PROPOSAL_KEY, DATABASE } = env;
    const isProposal = new URL(request.url).pathname === "/proposals";
    const key = isProposal ? PROPOSAL_KEY : KEY;
    if (!key || !(await isKey(request.headers.get("authorization"), key))) return new Response(null, { status: 401 });
    if (isProposal) return propose(request, env, context);
    if (request.method === "POST") {
      const found = await request.json();
      // All of it is saved, or none of it.
      await DATABASE.batch(Object.keys(WRITE).map((name) => DATABASE.prepare(WRITE[name]).bind(JSON.stringify(found[name]))));
    } else if (request.method !== "GET") {
      return new Response(null, { status: 405 });
    }
    return Response.json(await read(DATABASE));
  },
};
