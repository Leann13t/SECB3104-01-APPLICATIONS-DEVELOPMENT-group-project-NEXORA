import { createClient } from "npm:@supabase/supabase-js@2";
import { enhance, parseDraft } from "./story.ts";

const headers = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
  "Cache-Control": "no-store",
};

Deno.serve(async (req) => {
  const reply = (body: unknown, status = 200) => Response.json(body, { headers, status });
  if (req.method === "OPTIONS") return new Response("ok", { headers });
  if (req.method !== "POST") return reply({ error: "POST required" }, 405);
  const token = req.headers.get("Authorization")?.match(/^Bearer (.+)$/i)?.[1];
  if (!token) return reply({ error: "Sign in required" }, 401);
  const client = createClient(Deno.env.get("SUPABASE_URL")!, Deno.env.get("SUPABASE_ANON_KEY")!);
  const { data, error } = await client.auth.getUser(token);
  if (error || !data.user || data.user.is_anonymous) return reply({ error: "Sign in required" }, 401);
  if (Number(req.headers.get("content-length")) > 65536) return reply({ error: "Draft too long" }, 413);
  const draft = parseDraft(await req.json().catch(() => null));
  if (!draft) return reply({ error: "Invalid draft" }, 400);
  const key = Deno.env.get("GEMINI_API_KEY");
  if (!key) return reply({ error: "Assistant unavailable" }, 503);
  try {
    const model = Deno.env.get("STORY_GEMINI_MODEL") || "gemini-3.1-flash-lite";
    const result = await enhance(draft, key, model);
    return result ? reply(result) : reply({ error: "Try again later" }, 429);
  } catch (error) {
    // Never log the draft, provider response or key.
    const kind = error instanceof Error ? error.name : "Unknown";
    console.error("Story generation failed", kind);
    if (kind === "TimeoutError" || kind === "AbortError") {
      return reply({ error: "Generation timed out" }, 504);
    }
    return reply({ error: "Could not generate suggestion" }, 502);
  }
});
