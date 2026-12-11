import { createHash } from "node:crypto";
import { pathToFileURL } from "node:url";

const repo = "itschase/BlockTok";
const queue = "https://apps.itschase.workers.dev/api/blocktok/v1/public-issue-queue";
const uuid = /^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/;
const version = /^\d{1,3}\.\d{1,3}(?:\.\d{1,3})?$/;
const safeEvent = /^[a-z_]{1,36}$/;
const safeDetail = /^[A-Za-z0-9 .:#'-]{1,104}$/;

export function makeIssue(row) {
  const { id, report } = row ?? {};
  if (!uuid.test(id ?? "") || report?.schema !== 3 || report.publication !== "github_public" ||
      ![report.blocktok,report.tiktok,report.ios].every(v=>typeof v==="string"&&version.test(v)) ||
      !Array.isArray(report.events) || report.events.length < 1 || report.events.length > 600) return null;
  if (!report.events.every(e=>Array.isArray(e)&&e.length===5&&
      Number.isSafeInteger(e[0])&&e[0]>=0&&e[0]<=604800000&&
      typeof e[1]==="string"&&safeEvent.test(e[1])&&typeof e[2]==="string"&&safeEvent.test(e[2])&&
      Number.isSafeInteger(e[3])&&e[3]>=0&&e[3]<=100000&&
      Array.isArray(e[4])&&e[4].length<=20&&e[4].every(x=>typeof x==="string"&&safeDetail.test(x)&&
          !x.startsWith("UI class: ")&&!x.startsWith("Native selector: ")))) return null;
  const marker = createHash("sha256").update(id).digest("hex");
  const body = [
    "<!-- blocktok-public-report:"+marker+" -->",
    "Submitted from BlockTok with explicit consent to public posting. Times are milliseconds since logging began.",
    "",
    "BlockTok "+report.blocktok+" | TikTok "+report.tiktok+" | iOS "+report.ios,
    "",
    "```text",
    ...report.events.map(e=>[e[0],e[1],e[2],e[3]||"-",e[4].join("; ")].join(" | ")),
    "```",
  ].join("\n");
  if (Buffer.byteLength(body)>62000) return null;
  return { title:"BlockTok diagnostic ("+marker.slice(0,12)+")",body,
    assignees:["itschase"], labels:["bug"],type:"Bug",status:"Todo" };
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
  if (!queueKey) { console.log("Public intake not enabled."); return; }
  if (!githubToken) throw new Error("GitHub issues credential missing.");
  const base="https://api.github.com/repos/"+repo;
  const ids = new Set();
  let cursor = null;
  for (let page = 0; page < 8; page++) {
    const u = new URL(queue);
    if (cursor) u.searchParams.set("cursor",cursor);
    const result = await json(u.href,queueKey);
    if (!Array.isArray(result?.ids)||!result.ids.every(id=>typeof id==="string"&&uuid.test(id))||
        (result.cursor!==null&&(typeof result.cursor!=="string"||result.cursor.length>2048))) throw new Error("Invalid issue queue.");
    for (const id of result.ids) ids.add(id);
    cursor = result.cursor;
    if(!cursor) break;
  }
  if (!ids.size) { console.log("No opted-in reports."); return; }
  const existing = new Set();
  const since = new Date(Date.now()-8*86400000).toISOString();
  for (let page = 1; page <= 20; page++) {
    const list = await json(base+"/issues?state=all&per_page=100&since="+encodeURIComponent(since)+"&page="+page,githubToken);
    if (!Array.isArray(list))throw new Error("Could not verify prior issues.");
    for(const issue of list){
      if (issue.pull_request || issue.user?.login !== "github-actions[bot]") continue;
      const marker = issue.body?.match(/^<!-- blocktok-public-report:([a-f0-9]{64}) -->/);
      if(marker) existing.add(marker[1]);
    }
    if(list.length<100)break;
    if(page===20)throw new Error("Too many recent issues to verify duplicates safely.");
  }
  let posted=0, metadataMissing=0;
  for (const id of ids) {
    const marker=createHash("sha256").update(id).digest("hex");
    if(existing.has(marker)) continue;
    const row=await json(queue+"?id="+id,queueKey,{allowMissing:true});
    if(!row)continue;
    const payload=makeIssue(row);
    if (!payload || row.id!==id) throw new Error("Refused to post an invalid opted-in report.");
    const issue=await json(base+"/issues",githubToken,{method:"POST",
      headers:{"Content-Type":"application/json","Accept":"application/vnd.github+json"},body:JSON.stringify(payload)});
    if (!issue.number) throw new Error("GitHub did not confirm the issue.");
    if (!issue.assignees?.some(a=>a.login==="itschase") || !issue.labels?.some(l=>l.name==="bug") ||
        (issue.type?.name ?? issue.type)!=="Bug" || issue.status!=="Todo"){
      metadataMissing++;
      console.log("Issue #"+issue.number+" created, but GitHub did not confirm all requested fields.");
    } else console.log("Issue #"+issue.number+" created.");
    if(++posted>=4)break;
  }
  if(metadataMissing)throw new Error("One or more issues require checking the type, status, label or assignee.");
}

if(process.argv[1]&&import.meta.url===pathToFileURL(process.argv[1]).href)
  await publish(process.env.ISSUE_QUEUE_KEY,process.env.GH_TOKEN);
