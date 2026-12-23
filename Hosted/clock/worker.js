/**
 * Starts the Refresh workflow on time, and emails the owner when the data stops updating.
 * GitHub's own timer ran 60 of the 130 times it was due. The clock has no web address, so nobody else can set it off.
 */
const WORKFLOW = "https://api.github.com/repos/Mikerpen22/tingkanting/actions/workflows/refresh.yml";
// An hour short of a day, so the check at the same time tomorrow already counts.
const TOO_LONG = 23 * 60 * 60 * 1000;

async function github(token, path, options) {
  const response = await fetch(WORKFLOW + path, {
    ...options,
    headers: { authorization: `Bearer ${token}`, accept: "application/vnd.github+json", "user-agent": "tingkanting-clock" },
  });
  if (!response.ok) throw new Error(`GitHub answered ${response.status}`);
  return response;
}

export default {
  async scheduled({ scheduledTime }, { GITHUB_TOKEN, ALERT_FROM, ALERT_TO, EMAIL }) {
    try {
      await github(GITHUB_TOKEN, "/dispatches", { method: "POST", body: JSON.stringify({ ref: "main" }) });
      // A run succeeds only after it has fetched the published files the way a phone does.
      const runs = await (await github(GITHUB_TOKEN, "/runs?branch=main&status=success&per_page=1")).json();
      const last = runs.workflow_runs[0].updated_at;
      if (scheduledTime - Date.parse(last) > TOO_LONG) throw new Error(`No refresh has worked since ${last}`);
    } catch (error) {
      await EMAIL.send({
        from: ALERT_FROM,
        to: ALERT_TO,
        subject: "停看聽的資料沒有更新",
        text: `${error.message}\n\nhttps://github.com/Mikerpen22/tingkanting/actions/workflows/refresh.yml`,
      });
      throw error;
    }
  },
};
