import test from "node:test";
import assert from "node:assert/strict";
import { makeIssue, hasExpectedFields } from "./publish-diagnostic-issues.mjs";
test("publishes a ticket reference but never a diagnostic, path or receipt",()=>{
 const marker="0".repeat(64);
 const issue=makeIssue(marker,"1.2.1");
 assert.equal(issue.title,"BlockTok 1.2.1 diagnostic (000000000000)");
 assert.equal(makeIssue(marker,"1.2.1 @anyone").title,"BlockTok diagnostic (000000000000)");
 assert.ok(issue.body.includes(marker));
 assert.ok(!issue.body.includes("https://"));
 assert.ok(!issue.body.includes("/inbox/"));
 assert.deepEqual([issue.assignees,issue.labels,issue.type,issue.status],[["itschase"],["bug"],"Bug","Todo"]);
 assert.equal(makeIssue("private-report-uuid"),null);
 assert.equal(hasExpectedFields({assignees:[{login:"itschase"}],labels:[{name:"bug"}],type:{name:"Bug"},status:{name:"Todo"}}),true);
});
