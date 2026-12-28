import test from "node:test";
import assert from "node:assert/strict";
import { requestReview } from "./gemini.ts";

const primary = "gemini-3.1-flash-lite";
const payload = JSON.stringify({ parts: ["example text", "example photo"] });
for (const failure of [503, "timeout"]) {
  test("same payload goes to fallback once after " + failure, async () => {
    const calls = [];
    const result = await requestReview(payload, "fake", primary, async (url, options) => {
      calls.push(url);
      assert.equal(options.body, payload);
      if (calls.length === 1) {
        if (failure === 503) return new Response(null, {status: 503});
        throw new DOMException("slow", "TimeoutError");
      }
      return Response.json({approved: false});
    });
    assert.deepEqual(result, {approved: false});
    assert.equal(calls.length, 2);
    assert.match(calls[1], /gemini-flash-latest/);
  });
}
test("safety blocks and completed decisions never trigger fallback", async () => {
  for (const decision of [{promptFeedback:{blockReason:"SAFETY"}}, {approved:false}, {approved:true}]) {
    let calls = 0;
    assert.deepEqual(await requestReview(payload, "fake", primary, async () => {
      calls++;
      return Response.json(decision);
    }), decision);
    assert.equal(calls, 1);
  }
});
test("fails closed on persistent outages, auth and quota errors", async () => {
  for (const status of [503, 403, 429]) {
    let calls = 0;
    await assert.rejects(requestReview(payload, "fake", primary, async () => {
      calls++;
      return new Response(null, {status});
    }), /Gemini HTTP/);
    assert.equal(calls, status === 503 ? 2 : 1);
  }
});
