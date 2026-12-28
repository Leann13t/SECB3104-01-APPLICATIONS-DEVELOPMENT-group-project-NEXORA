import test from "node:test";
import assert from "node:assert/strict";
import { parseDraft, enhance } from "./story.ts";

const draft = { title: "Market", category: "Food", description: "I ate here", significance: "" };
const reply = (result, finishReason = "STOP") => Response.json({
  candidates: [{ finishReason, content: { parts: [{ text: JSON.stringify(result) }] } }],
});
test("rejects missing, blank or oversized input and strips unrelated data", () => {
  assert.equal(parseDraft(null), null);
  assert.equal(parseDraft({ ...draft, description: " " }), null);
  assert.equal(parseDraft({ ...draft, title: "x".repeat(3001) }), null);
  assert.deepEqual(parseDraft({ ...draft, latitude: 10, photo: "private" }), draft);
});
test("uses submitted text and does not add missing significance", async () => {
  const result = await enhance(draft, "fake", "model", async (_, init) => {
    const body = JSON.parse(init.body);
    assert.deepEqual(JSON.parse(body.contents[0].parts[0].text), draft);
    return reply({ description: "I ate here.", significance: "Invented history" });
  });
  assert.deepEqual(result, { description: "I ate here.", significance: "" });
});
test("keeps both supplied fields and rejects incomplete edits", async () => {
  const input = { ...draft, significance: "family meals" };
  const edit = { description: "I ate here.", significance: "Family meals." };
  assert.deepEqual(await enhance(input, "fake", "model", async () => reply(edit)), edit);
  await assert.rejects(enhance(input, "fake", "model", async () => reply({ description: "missing notes" })));
  await assert.rejects(enhance(input, "fake", "model", async () => reply(edit, "SAFETY")));
  assert.equal(await enhance(input, "fake", "model", async () => new Response(null, {status: 429})), null);
});

test("a timeout or 503 uses a different model once", async () => {
  for (const failure of [503, "timeout"]) {
    const urls = [];
    const result = await enhance(draft, "fake", "gemini-3.1-flash-lite", async url => {
      urls.push(url);
      if (urls.length === 1) {
        if (failure === 503) return new Response(null, { status: 503 });
        throw new DOMException("timeout", "TimeoutError");
      }
      return reply({description: "I ate here.", significance: ""});
    });
    assert.equal(result.description, "I ate here.");
    assert.equal(urls.length, 2);
    assert.match(urls[1], /gemini-flash-latest/);
  }
});

test("does not retry invalid keys or quota errors, caps service failures", async () => {
  for (const status of [403, 429, 503]) {
    let count = 0;
    const pending = enhance(draft, "fake", "primary", async () => {
      count++;
      return new Response(null, {status});
    });
    if (status === 429) assert.equal(await pending, null);
    else await assert.rejects(pending);
    assert.equal(count, status === 503 ? 2 : 1);
  }
});
