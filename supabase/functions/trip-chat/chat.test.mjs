import test from "node:test";
import assert from "node:assert/strict";
import {answer,parseTurns} from "./chat.ts";

const turns = [{role:"user",text:"Plan a day in Rome"}];
test("requires bounded alternating chat turns, drops extra fields",()=>{
  assert.deepEqual(parseTurns([{...turns[0],gps:"hidden"}]),turns);
  for (const bad of [[],[...turns,...turns,...turns],[{role:"system",text:"test"}],
    [{role:"user",text:"  "}],[{role:"user",text:"a".repeat(1501)}], Array(11).fill(turns[0])]) {
    assert.equal(parseTurns(bad),null);
  }
});
test("retries temporary failure once and returns only visible reply text", async()=>{
  const calls=[];
  const result=await answer(turns,"fake",async(url,init)=>{
    calls.push(url);
    assert.equal(JSON.parse(init.body).contents[0].parts[0].text,turns[0].text);
    if(calls.length===1) return new Response(null,{status:503});
    return Response.json({candidates:[{finishReason:"STOP",content:{parts:[{thought:true,text:"hidden"},{text:"Try the Forum."}]}}]});
  });
  assert.equal(calls.length,2);
  assert.notEqual(calls[0],calls[1]);
  assert.deepEqual(result,{status:200,text:"Try the Forum."});
});
test("blocked or rate-limited responses are never retried", async()=>{
  for (const status of [422,429]) {
    let calls=0;
    const result=await answer(turns,"fake",async()=>{
      calls++;
      return status===422 ? Response.json({promptFeedback:{blockReason:"SAFETY"}}):new Response(null,{status});
    });
    assert.equal(result.status,status);
    assert.equal(calls,1);
  }
});
