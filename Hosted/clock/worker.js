/**
 * Starts the Refresh workflow on time, and when the database gets a new proposal. GitHub's own timer ran 60 of the 130
 * times it was due. The clock has no web address: only the database's Worker can call it, through its binding.
 * Refresh raises the alarm if the clock stops.
 */
const REFRESH = "https://api.github.com/repos/Mikerpen22/tingkanting/actions/workflows/refresh.yml/dispatches";

async function start({ GITHUB_TOKEN }) {
  const answer = await fetch(REFRESH, {
    method: "POST",
    headers: { authorization: `Bearer ${GITHUB_TOKEN}`, accept: "application/vnd.github+json", "user-agent": "tingkanting-clock" },
    body: JSON.stringify({ ref: "main" }),
  });
  if (!answer.ok) throw new Error(`GitHub answered ${answer.status}`);
}

export default {
  scheduled: (_, env) => start(env),
  async fetch(_, env) {
    await start(env);
    return new Response(null, { status: 204 });
  },
};
