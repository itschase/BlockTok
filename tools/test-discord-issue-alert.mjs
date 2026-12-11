import test from "node:test";
import assert from "node:assert/strict";
import { notifyIssue } from "./discord-issue-alert.mjs";
const url="https://discord.com/api/webhooks/123456789012345678/"+("x".repeat(50));
test("only canonical issue link and number reach Discord; no mentions",async(t)=>{
  t.mock.method(globalThis,"fetch",async (u,init)=>{
    assert.equal(u,url+"?wait=true");
    assert.equal(init.redirect,"error");
    assert.deepEqual(JSON.parse(init.body),{
      content:"New BlockTok issue #12: <https://github.com/itschase/blocktok-diagnostics/issues/12>",
      allowed_mentions:{parse:[]}
    });
    return Response.json({id:"123456789012345678"});
  });
  await notifyIssue("itschase/blocktok-diagnostics",12,url);
  await assert.rejects(()=>notifyIssue("other/repo",12,url),/Invalid issue notification target/);
  await assert.rejects(()=>notifyIssue("itschase/BlockTok",12,"https://other.test/"+url),/Invalid Discord/);
});
