/**
 * The only way to the database. The data job reads what we know with GET, and saves what it found with POST.
 * Phones never come here, so a flood of requests can't reach them.
 */
const READ = {
  incidents: `SELECT id, company, organisation AS organisationID, date, summary, exposed, denies_leak AS deniesLeak, source
    FROM incidents WHERE date > date('now', '-121 days')`,
  filings: "SELECT original FROM filings WHERE filed > date('now', '-90 days') ORDER BY id DESC",
  withdrawn: "SELECT id FROM withdrawals ORDER BY id",
  final: "SELECT id FROM incidents WHERE final = 1",
  proposals: "SELECT file, content, verdict FROM proposals WHERE at > datetime('now', '-7 days')",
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
  proposals: `INSERT INTO proposals (file, content, verdict)
    SELECT value->>'file', value->>'content', value->>'verdict' FROM json_each(?) WHERE true
    ON CONFLICT (file) DO UPDATE SET content = excluded.content, verdict = excluded.verdict, at = datetime('now')`,
};

async function read(database) {
  const names = Object.keys(READ);
  const answers = await database.batch(names.map((name) => database.prepare(READ[name])));
  const { incidents, filings, withdrawn, final, proposals } = Object.fromEntries(names.map((name, index) => [name, answers[index].results]));
  return {
    incidents: incidents.map((row) => ({ ...row, exposed: JSON.parse(row.exposed), deniesLeak: row.deniesLeak === 1 })),
    filings: filings.map((row) => JSON.parse(row.original)),
    withdrawn: withdrawn.map((row) => row.id),
    final: final.map((row) => row.id),
    proposals: Object.fromEntries(proposals.map(({ file, ...rest }) => [file, rest])),
  };
}

/** Compares fingerprints, so the time it takes says nothing about the key. */
async function isKey(given, key) {
  const [one, other] = await Promise.all([given ?? "", `Bearer ${key}`].map((text) => crypto.subtle.digest("SHA-256", new TextEncoder().encode(text))));
  return crypto.subtle.timingSafeEqual(one, other);
}

export default {
  async fetch(request, { KEY, DATABASE }) {
    if (!KEY || !(await isKey(request.headers.get("authorization"), KEY))) return new Response(null, { status: 401 });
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
