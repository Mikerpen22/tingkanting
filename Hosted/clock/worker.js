/**
 * Starts the Refresh workflow on time. GitHub's own timer ran 60 of the 130 times it was due.
 * The clock has no web address, so nobody else can set it off. Refresh raises the alarm if the clock stops.
 */
const REFRESH = "https://api.github.com/repos/Mikerpen22/tingkanting/actions/workflows/refresh.yml/dispatches";

export default {
  async scheduled(_, { GITHUB_TOKEN }) {
    const answer = await fetch(REFRESH, {
      method: "POST",
      headers: { authorization: `Bearer ${GITHUB_TOKEN}`, accept: "application/vnd.github+json", "user-agent": "tingkanting-clock" },
      body: JSON.stringify({ ref: "main" }),
    });
    if (!answer.ok) throw new Error(`GitHub answered ${answer.status}`);
  },
};
