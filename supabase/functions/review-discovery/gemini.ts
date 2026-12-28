// Retry service failures only. A completed review, including a safety block,
// must never be sent to another model for a second opinion.
export async function requestReview(
  body: string,
  key: string,
  primary: string,
  request: typeof fetch = fetch,
) {
  const lite = "gemini-3.1-flash-lite";
  const fallback = primary === lite ? "gemini-flash-latest" : lite;
  for (const model of [primary, fallback]) {
    const signal = AbortSignal.timeout(20000);
    try {
      const response = await request(
        "https://generativelanguage.googleapis.com/v1beta/models/" +
          encodeURIComponent(model) + ":generateContent",
        {
          method: "POST",
          headers: { "Content-Type": "application/json", "x-goog-api-key": key },
          body,
          signal,
        },
      );
      if (response.ok) return await response.json();
      await response.body?.cancel();
      if (model === primary && [500, 502, 503, 504].includes(response.status)) {
        console.warn("Review model unavailable, retrying once", response.status);
        continue;
      }
      throw new Error("Gemini HTTP " + response.status);
    } catch (error) {
      if (model === primary && (signal.aborted ||
          (error instanceof Error && error.name === "TimeoutError"))) {
        console.warn("Review timed out, retrying once");
        continue;
      }
      throw error;
    }
  }
  throw new Error("Review unavailable");
}
