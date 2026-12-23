/**
 * The only way to the database. The data job reads what we know with GET, and saves what it found with POST.
 * Phones never come here, so a flood of requests can't reach them.
 */
// D1 refuses a single column value over 1 MB, so long lists split into chunks well below that.
const CHUNK = 400_000;

function list(item, from, order) {
  return `SELECT group_concat(item ORDER BY n) AS part FROM (
    SELECT item, n,
      SUM(length(CAST(item AS BLOB)) + 1) OVER (ORDER BY n ROWS UNBOUNDED PRECEDING) / ${CHUNK} AS chunk
    FROM (SELECT ${item} AS item, ROW_NUMBER() OVER (ORDER BY ${order}) AS n FROM ${from})
  ) GROUP BY chunk ORDER BY chunk`;
}

const READ = [
  [
    "incidents",
    list(
      `json_object('id', id, 'company', company, 'organisationID', organisation, 'date', date, 'summary', summary,
        'exposed', json(exposed), 'deniesLeak', json(CASE WHEN denies_leak = 1 THEN 'true' ELSE 'false' END), 'source', source)`,
      "incidents WHERE date > date('now', '-121 days')",
      "id",
    ),
    "[",
    "]",
  ],
  ["filings", list("original", "filings WHERE filed > date('now', '-90 days')", "id DESC"), "[", "]"],
  ["withdrawn", list("json_quote(id)", "withdrawals", "id"), "[", "]"],
  ["final", list("json_quote(id)", "incidents WHERE final = 1", "id"), "[", "]"],
  [
    "proposals",
    list("json_quote(file) || ':' || json_object('content', content, 'verdict', verdict)", "proposals WHERE at > datetime('now', '-7 days')", "file"),
    "{",
    "}",
  ],
];

const WRITE = {
  incidents: `INSERT INTO incidents (id, company, organisation, date, summary, exposed, denies_leak, source)
    SELECT value->>'id', value->>'company', value->>'organisationID', value->>'date', value->>'summary', value->'exposed', value->>'deniesLeak', value->>'source'
    FROM json_each(?) WHERE true
    ON CONFLICT (id) DO UPDATE SET company = excluded.company, organisation = excluded.organisation, date = excluded.date,
      summary = excluded.summary, exposed = excluded.exposed, denies_leak = excluded.denies_leak, source = excluded.source
    WHERE incidents.final = 0 AND (
      incidents.company IS NOT excluded.company
      OR incidents.organisation IS NOT excluded.organisation
      OR incidents.date IS NOT excluded.date
      OR incidents.summary IS NOT excluded.summary
      OR json(incidents.exposed) IS NOT json(excluded.exposed)
      OR incidents.denies_leak IS NOT excluded.denies_leak
      OR incidents.source IS NOT excluded.source
    )`,
  filings: `INSERT INTO filings
    SELECT value->>'id', value->>'filed', value->>'company', value->'original' FROM json_each(?) WHERE true
    ON CONFLICT (id) DO NOTHING`,
  proposals: `INSERT INTO proposals (file, content, verdict)
    SELECT value->>'file', value->>'content', value->>'verdict' FROM json_each(?) WHERE true
    ON CONFLICT (file) DO UPDATE SET content = excluded.content, verdict = excluded.verdict, at = datetime('now')`,
};

async function read(database) {
  const answers = await database.batch(READ.map(([, sql]) => database.prepare(sql)));
  const fields = READ.map(([name, , open, close], index) =>
    `"${name}":${open}${answers[index].results.map((row) => row.part).join(",")}${close}`);
  return `{${fields.join(",")}}`;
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
      let found;
      try {
        found = await request.json();
      } catch {
        return new Response(null, { status: 400 });
      }
      if (!found || typeof found !== "object" || Object.keys(WRITE).some((name) => !Array.isArray(found[name]))) {
        return new Response(null, { status: 400 });
      }
      // All of it is saved, or none of it.
      await DATABASE.batch(Object.keys(WRITE).map((name) => DATABASE.prepare(WRITE[name]).bind(JSON.stringify(found[name]))));
    } else if (request.method !== "GET") {
      return new Response(null, { status: 405 });
    }
    return new Response(await read(DATABASE), { headers: { "content-type": "application/json" } });
  },
};
