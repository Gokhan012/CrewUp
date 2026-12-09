import { createClient } from "npm:@supabase/supabase-js@2";
import {
  attemptPlan,
  BUSY_STATUSES,
  buildRequest,
  callWithFallback,
  outputText,
  parseResult,
} from "./receipt.ts";

const GEMINI_URL = "https://generativelanguage.googleapis.com/v1beta/interactions";
const DEFAULT_MODEL = "gemini-3.5-flash-lite";
const DEFAULT_FALLBACK_MODEL = "gemini-3.1-flash-lite";
const MAX_IMAGE_BASE64_LENGTH = 8 * 1024 * 1024;
const ALLOWED_TYPES = new Set(["image/jpeg", "image/png", "image/webp"]);

function reply(status: number, body: unknown) {
  return new Response(JSON.stringify(body), {
    status,
    headers: { "Content-Type": "application/json" },
  });
}

Deno.serve(async (req) => {
  if (req.method !== "POST") return reply(405, { error: "method_not_allowed" });

  const token = req.headers.get("Authorization")?.replace(/^Bearer\s+/i, "");
  if (!token) return reply(401, { error: "unauthorized" });
  const supabase = createClient(
    Deno.env.get("SUPABASE_URL")!,
    Deno.env.get("SUPABASE_ANON_KEY")!,
  );
  const { data: auth, error: authError } = await supabase.auth.getUser(token);
  if (authError || !auth.user) return reply(401, { error: "unauthorized" });

  const apiKey = Deno.env.get("GEMINI_API_KEY");
  if (!apiKey) return reply(500, { error: "not_configured" });

  let image: unknown;
  let mimeType: unknown;
  try {
    ({ image, mime_type: mimeType } = await req.json());
  } catch {
    return reply(400, { error: "bad_request" });
  }
  if (
    typeof image !== "string" || image.length === 0 ||
    image.length > MAX_IMAGE_BASE64_LENGTH ||
    typeof mimeType !== "string" || !ALLOWED_TYPES.has(mimeType)
  ) {
    return reply(400, { error: "bad_request" });
  }

  const plan = attemptPlan(
    Deno.env.get("GEMINI_MODEL") || DEFAULT_MODEL,
    Deno.env.get("GEMINI_FALLBACK_MODEL") || DEFAULT_FALLBACK_MODEL,
  );
  const { model, response: gemini } = await callWithFallback(
    plan,
    (model, signal) =>
      fetch(GEMINI_URL, {
        method: "POST",
        signal,
        headers: {
          "Content-Type": "application/json",
          "x-goog-api-key": apiKey,
        },
        body: JSON.stringify(buildRequest(model, image, mimeType)),
      }),
  );
  if (!gemini.ok) {
    console.error(
      "gemini",
      model,
      gemini.status,
      (await gemini.text()).slice(0, 500),
    );
    if (gemini.status === 429) return reply(429, { error: "quota" });
    if (BUSY_STATUSES.has(gemini.status)) return reply(503, { error: "busy" });
    return reply(502, { error: "upstream" });
  }

  const text = outputText(await gemini.json());
  if (!text) return reply(502, { error: "empty_output" });
  try {
    return reply(200, parseResult(text));
  } catch (error) {
    console.error("parse", String(error), text.slice(0, 200));
    return reply(502, { error: "bad_output" });
  }
});
