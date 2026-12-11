import { readFile } from "node:fs/promises";
import { pathToFileURL } from "node:url";

const names = new Map([
  ["itschase/blocktok", "itschase/BlockTok"],
  ["itschase/blocktok-diagnostics", "itschase/blocktok-diagnostics"],
]);

export async function notifyIssue(repository, number, webhook) {
  const repo = names.get(String(repository).toLowerCase());
  if (!repo || !Number.isSafeInteger(number) || number < 1)
    throw new Error("Invalid issue notification target.");
  if (!webhook) throw new Error("Discord issue webhook is not configured.");
  const url = /^https:\/\/discord\.com\/api\/webhooks\/[0-9]{17,22}\/[A-Za-z0-9_-]{40,100}$/.test(webhook) ? webhook : null;
  if (!url) throw new Error("Invalid Discord issue webhook configuration.");
  const payload = {
    content: "New BlockTok issue #"+number+": <https://github.com/"+repo+"/issues/"+number+">",
    allowed_mentions: { parse: [] },
  };
  let response;
  try {
    response = await fetch(url+"?wait=true",{
      method:"POST", headers:{"Content-Type":"application/json"}, body:JSON.stringify(payload),
      redirect:"error",signal:AbortSignal.timeout(12000)
    });
  } catch { throw new Error("Discord delivery could not be confirmed."); }
  if (response.status !== 200) throw new Error("Discord returned HTTP "+response.status+" for issue #"+number+".");
  const receipt=await response.json().catch(()=>null);
  if (!/^\d{17,22}$/.test(receipt?.id ?? "")) throw new Error("Discord did not return a delivery receipt.");
  console.log("Discord accepted the alert for issue #"+number+".");
}

if (process.argv[1] && import.meta.url === pathToFileURL(process.argv[1]).href) {
  const event = JSON.parse(await readFile(process.env.GITHUB_EVENT_PATH,"utf8"));
  if (process.env.GITHUB_EVENT_NAME !== "issues" || event.action !== "opened" ||
      event.repository?.full_name !== process.env.GITHUB_REPOSITORY || !event.issue || event.issue.pull_request) {
    throw new Error("Not a new issue event in the expected repository.");
  }
  await notifyIssue(event.repository.full_name,event.issue.number,process.env.DISCORD_ISSUES_WEBHOOK);
}
