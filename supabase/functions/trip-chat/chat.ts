type Turn = {role: "user" | "model"; text: string};

export function parseTurns(input: unknown): Turn[] | null {
  if (!Array.isArray(input) || input.length > 9 || input.length % 2 !== 1) return null;
  const result: Turn[] = [];
  for (const [index, item] of input.entries()) {
    const role = index % 2 === 0 ? "user" : "model";
    if (item?.role !== role || typeof item.text !== "string") return null;
    const text = item.text.trim();
    if (!text || text.length > (role === "user" ? 1500 : 5000)) return null;
    result.push({ role, text });
  }
  return result;
}

const instructions = [
  "You are Lora, the friendly AI assistant in LoraGuide, a worldwide cultural discovery app.",
  "Answer general questions as well as planning trips. Reply in the user's language, with concise plain text, no Markdown formatting.",
  "For trips, ask for the destination if missing. Adapt to timing, budget, interests and access needs. Suggest named places, local dishes, cultural etiquette and practical routes.",
  "Do not invent venues, exact prices or current opening hours. Mention when details should be checked locally. You have no live search, map, GPS, bookings or private account access.",
  "App help: Map searches places. Add lets users submit past visits by pinning the venue. Profile lists contributions and bookmarks. Cultural Hunt needs a visit within 50 m.",
  "Never ask for passwords, keys or payment information. Keep replies under 300 words.",
].join(" ");

export async function answer(turns: Turn[], key: string, request: typeof fetch = fetch) {
  const body = JSON.stringify({
    systemInstruction: {parts: [{text: instructions}]},
    contents: turns.map(({role, text}) => ({role, parts: [{text}]})),
    generationConfig: {maxOutputTokens: 2048, temperature: 0.5},
  });
  const primary = "gemini-3.1-flash-lite";
  for (const model of [primary, "gemini-flash-latest"]) {
    const signal = AbortSignal.timeout(20000);
    try {
      const response = await request(
        "https://generativelanguage.googleapis.com/v1beta/models/" + model + ":generateContent",
        { method: "POST", body, signal, headers: {"Content-Type":"application/json","x-goog-api-key":key} },
      );
      if (!response.ok) {
        await response.body?.cancel();
        if (model === primary && [500,502,503,504].includes(response.status)) continue;
        return {status: response.status === 429 ? 429 : 502, text: ""};
      }
      const data = await response.json();
      const candidate = data.candidates?.[0];
      if (data.promptFeedback?.blockReason || candidate?.finishReason === "SAFETY") {
        return {status: 422, text: ""};
      }
      const text = candidate?.content?.parts
        ?.filter((p: {thought?: boolean; text?: string}) => !p.thought && typeof p.text === "string")
        .map((p: {text: string}) => p.text).join("").trim();
      if (!text || candidate.finishReason !== "STOP" || text.length > 5000) {
        return {status: 502, text: ""};
      }
      return {status: 200, text};
    } catch (e) {
      if (model === primary && (signal.aborted || e instanceof TypeError)) continue;
      return {status: signal.aborted ? 504 : 502, text: ""};
    }
  }
  return {status: 502, text: ""};
}
