import { createClient } from "npm:@supabase/supabase-js@2";
import { answer, parseTurns } from "./chat.ts";

const headers = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
  "Cache-Control": "no-store",
};

Deno.serve(async (req) => {
  const reply = (status: number, text = "") => Response.json({text}, {status, headers});
  if (req.method === "OPTIONS") return new Response("ok", {headers});
  if (req.method !== "POST") return reply(405);
  const token = req.headers.get("Authorization")?.match(/^Bearer (.+)$/i)?.[1];
  if (!token) return reply(401);
  const client = createClient(Deno.env.get("SUPABASE_URL")!, Deno.env.get("SUPABASE_ANON_KEY")!);
  const {data, error} = await client.auth.getUser(token);
  if (error || !data.user || data.user.is_anonymous) return reply(401);
  if (Number(req.headers.get("content-length")) > 100000) return reply(413);
  const payload = await req.json().catch(() => null);
  const turns = parseTurns(payload?.messages);
  if (!turns) return reply(400);
  const key = Deno.env.get("GEMINI_API_KEY");
  if (!key) return reply(503);
  const result = await answer(turns, key);
  return reply(result.status, result.text);
});
