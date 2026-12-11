import { notifyIssue } from "./discord-issue-alert.mjs";
import { pathToFileURL } from "node:url";

const repo = "itschase/BlockTok";
const queue = "https://apps.itschase.workers.dev/api/blocktok/v1/ticket-queue";
const ticketId = /^[a-f0-9]{64}$/;
const releaseVersion = value => typeof value==="string"&&/^[0-9]{1,3}\.[0-9]{1,3}\.[0-9]{1,3}$/.test(value);
export function makeIssue(marker, build) {
  if(typeof marker!=="string"||!ticketId.test(marker)) return null;
  return {title:"BlockTok"+(releaseVersion(build)?" "+build:"")+" diagnostic ("+marker.slice(0,12)+")",
    body:"<!-- blocktok-diagnostic-ticket:"+marker+" -->\n"+
      "A BlockTok diagnostic is available for maintainers to review. Its log is not public and is not included in this issue.",
    assignees:["itschase"],labels:["bug"],type:"Bug",status:"Todo"};
}

export function hasExpectedFields(issue) {
  return Boolean(issue?.assignees?.some(a=>a.login==="itschase") && issue.labels?.some(l=>l.name==="bug") &&
    (issue.type?.name ?? issue.type)==="Bug" && String(issue.status?.name ?? issue.status).toLowerCase()==="todo");
}

async function json(url, key, request = {}) {
  const gh = url.startsWith("https://api.github.com/");
  const response = await fetch(url,{...request, redirect:"error",signal:AbortSignal.timeout(15000),
    headers:{Accept:"application/json",Authorization:"Bearer "+key,
      ...(gh?{"X-GitHub-Api-Version":"2026-03-10"}:{}),...request.headers}});
  if (response.status === 404 && request.allowMissing) return null;
  if (!response.ok) throw new Error((gh?"GitHub":"Issue queue")+" returned HTTP "+response.status);
  return response.json();
}

export async function publish(queueKey, githubToken) {
  if (!queueKey) { console.log("Ticket routing not enabled."); return; }
  if (!githubToken) throw new Error("GitHub issues credential missing.");
  const base="https://api.github.com/repos/"+repo;
  const repository = await json(base,githubToken);
  if(repository.id!==1490406458||repository.private!==false||repository.full_name?.toLowerCase()!==repo.toLowerCase())
    throw new Error("Refused to post: destination is not the expected BlockTok repository.");
  const ids = new Set(), versions=new Map();
  let cursor = null;
  for (let page = 0; page < 8; page++) {
    const u = new URL(queue);
    if (cursor) u.searchParams.set("cursor",cursor);
    const result = await json(u.href,queueKey);
    if (!Array.isArray(result?.ids)||!result.ids.every(id=>typeof id==="string"&&ticketId.test(id))||
        (result.cursor!==null&&(typeof result.cursor!=="string"||result.cursor.length>2048))) throw new Error("Invalid issue queue.");
    for (const id of result.ids) {
      ids.add(id);
      const reported=result.versions?.[id];
      if(releaseVersion(reported))versions.set(id,reported);
    }
    cursor = result.cursor;
    if(!cursor) break;
  }
  if (!ids.size) { console.log("No new diagnostic ticket references."); return; }
  const existing = new Set();
  const since = new Date(Date.now()-8*86400000).toISOString();
  for (let page = 1; page <= 20; page++) {
    const list = await json(base+"/issues?state=all&per_page=100&since="+encodeURIComponent(since)+"&page="+page,githubToken);
    if (!Array.isArray(list))throw new Error("Could not verify prior issues.");
    for(const issue of list){
      if (issue.pull_request || issue.user?.login !== "github-actions[bot]") continue;
      const marker = issue.body?.match(/^<!-- blocktok-diagnostic-ticket:([a-f0-9]{64}) -->/);
      if(marker) existing.add(marker[1]);
    }
    if(list.length<100)break;
    if(page===20)throw new Error("Too many recent issues to verify duplicates safely.");
  }
  let posted=0, metadataMissing=0;
  for (const id of ids) {
    const marker=id;
    if(existing.has(marker)) continue;
    const payload=makeIssue(id,versions.get(id));
    if(!payload) throw new Error("Invalid report reference.");
    const issue=await json(base+"/issues",githubToken,{method:"POST",
      headers:{"Content-Type":"application/json","Accept":"application/vnd.github+json"},body:JSON.stringify(payload)});
    if (!issue.number) throw new Error("GitHub did not confirm the issue.");
    if (!hasExpectedFields(issue)){
      metadataMissing++;
      console.log("Issue #"+issue.number+" created, but GitHub did not confirm all requested fields.");
    } else console.log("Issue #"+issue.number+" created.");
    // GITHUB_TOKEN issues do not trigger GitHub's issues:opened workflow.
    await notifyIssue(repo,issue.number,process.env.DISCORD_ISSUES_WEBHOOK);
    if(++posted>=4)break;
  }
  if(metadataMissing)throw new Error("One or more issues require checking the type, status, label or assignee.");
}

if(process.argv[1]&&import.meta.url===pathToFileURL(process.argv[1]).href)
  await publish(process.env.ISSUE_QUEUE_KEY,process.env.GH_TOKEN);
