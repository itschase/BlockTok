import test from "node:test";
import assert from "node:assert/strict";
import { makeIssue } from "./publish-diagnostic-issues.mjs";

const id="c103b162-07e4-46fe-ada0-d4f1d733a8ba";
const report={schema:3,publication:"github_public",blocktok:"1.2.1",tiktok:"48.1.0",ios:"27.2.1",
  events:[[150,"miss","observed",1,["Shop signal absent"]],[250,"shop","matched",1,["Shop matched"]]]};
test("issue includes entire redacted timeline and requested metadata",()=>{
  const issue=makeIssue({id,report});
  assert.deepEqual([issue.type,issue.status,issue.assignees,issue.labels],["Bug","Todo",["itschase"],["bug"]]);
  assert.match(issue.body,/150 \| miss \| observed \| 1 \| Shop signal absent/);
  assert.match(issue.body,/250 \| shop \| matched \| 1 \| Shop matched/);
  assert.equal(issue.body.includes(id),false);
  assert.deepEqual(makeIssue({id,report}),issue);
});
test("legacy reports and unapproved arbitrary text cannot post",()=>{
  assert.equal(makeIssue({id,report:{...report,schema:2}}),null);
  assert.equal(makeIssue({id,report:{...report,publication:undefined}}),null);
  assert.equal(makeIssue({id,report:{...report,events:[[0,"miss","observed",1,["@person"]]]}}),null);
  assert.equal(makeIssue({id,report:{...report,events:[[0,"miss","observed",1,["UI class: Something"]]]}}),null);
});
