export const MAX_TOTAL_KURUS = 100_000_000;
export const MAX_MERCHANT_LENGTH = 60;

const PROMPT = `This is a photo of a shop or restaurant receipt, usually Turkish.
Read it carefully and return:
- merchant: the shop or restaurant name as customers know it, short, in Title Case,
  without legal words such as "A.Ş.", "Ltd. Şti.", "Ticaret", "Sanayi", "Mağazacılık".
  Use "" if no name is readable.
- total: the final amount the customer paid, in Turkish lira, as a decimal number
  (for example 1234.50). Use the TOPLAM / GENEL TOPLAM / ÖDENECEK line, including VAT and
  service charge. Never use ARA TOPLAM, KDV, TOPKDV, discounts, PARA ÜSTÜ or cash handed over.
  On a Turkish receipt "1.234,50" means 1234.50.
  Use 0 if this is not a receipt or the total is not readable.
Do not guess digits you cannot read.`;

export function buildRequest(
  model: string,
  imageBase64: string,
  mimeType: string,
) {
  return {
    model,
    store: false,
    input: [
      { type: "text", text: PROMPT },
      { type: "image", data: imageBase64, mime_type: mimeType },
    ],
    response_format: {
      type: "text",
      mime_type: "application/json",
      schema: {
        type: "object",
        properties: {
          merchant: { type: "string" },
          total: { type: "number" },
        },
        required: ["merchant", "total"],
      },
    },
  };
}

export const BUSY_STATUSES = new Set([500, 503, 504]);
export const RETRY_DELAY_MS = 1000;
export const ATTEMPT_TIMEOUT_MS = 10_000;
export const TOTAL_BUDGET_MS = 25_000;
export const MIN_ATTEMPT_MS = 3_000;

export interface Attempt {
  model: string;
  delayMs: number;
}

export function attemptPlan(primary: string, fallback: string): Attempt[] {
  if (!fallback || fallback === primary) {
    return [
      { model: primary, delayMs: 0 },
      { model: primary, delayMs: RETRY_DELAY_MS },
    ];
  }
  return [
    { model: primary, delayMs: 0 },
    { model: fallback, delayMs: 0 },
    { model: primary, delayMs: RETRY_DELAY_MS },
  ];
}

export interface Budget {
  attemptMs: number;
  totalMs: number;
}

export interface Clock {
  now(): number;
  sleep(ms: number): Promise<void>;
}

const realClock: Clock = {
  now: () => Date.now(),
  sleep: (ms) => new Promise((resolve) => setTimeout(resolve, ms)),
};

export async function callWithFallback(
  plan: Attempt[],
  call: (model: string, signal: AbortSignal) => Promise<Response>,
  clock: Clock = realClock,
  budget: Budget = { attemptMs: ATTEMPT_TIMEOUT_MS, totalMs: TOTAL_BUDGET_MS },
): Promise<{ model: string; response: Response }> {
  const deadline = clock.now() + budget.totalMs;
  let last: { model: string; response: Response } | undefined;
  for (const { model, delayMs } of plan) {
    if (last && delayMs > 0) await clock.sleep(delayMs);
    const remaining = deadline - clock.now();
    if (last && remaining < MIN_ATTEMPT_MS) break;
    const response = await attempt(
      call,
      model,
      Math.min(budget.attemptMs, Math.max(remaining, 0)),
    );
    last = { model, response };
    if (response.ok || !BUSY_STATUSES.has(response.status)) return last;
    console.error(
      "gemini busy",
      model,
      response.status,
      (await response.clone().text()).slice(0, 300),
    );
  }
  return last!;
}

async function attempt(
  call: (model: string, signal: AbortSignal) => Promise<Response>,
  model: string,
  timeoutMs: number,
): Promise<Response> {
  const controller = new AbortController();
  const timer = setTimeout(() => controller.abort(), timeoutMs);
  try {
    const response = await call(model, controller.signal);
    const body = await response.arrayBuffer();
    return new Response(body, {
      status: response.status,
      headers: response.headers,
    });
  } catch (error) {
    const reason = controller.signal.aborted
      ? `timeout after ${timeoutMs} ms`
      : String(error);
    return new Response(JSON.stringify({ error: reason }), { status: 504 });
  } finally {
    clearTimeout(timer);
  }
}

export interface ReceiptResult {
  merchant: string | null;
  total_kurus: number | null;
}

type Step = { type?: string; content?: { type?: string; text?: string }[] };

export function outputText(interaction: unknown): string | null {
  const steps = (interaction as { steps?: Step[] })?.steps;
  if (!Array.isArray(steps)) return null;
  for (let i = steps.length - 1; i >= 0; i--) {
    const step = steps[i];
    if (step?.type !== "model_output" || !Array.isArray(step.content)) continue;
    const text = step.content
      .filter((block) => block?.type === "text" && typeof block.text === "string")
      .map((block) => block.text)
      .join("");
    if (text) return text;
  }
  return null;
}

export function parseResult(text: string): ReceiptResult {
  const cleaned = text.trim().replace(/^```(?:json)?\s*|\s*```$/g, "");
  const json = JSON.parse(cleaned) as { merchant?: unknown; total?: unknown };

  const merchant = typeof json.merchant === "string"
    ? Array.from(json.merchant.trim()).slice(0, MAX_MERCHANT_LENGTH).join("")
      .trim()
    : "";

  const total = typeof json.total === "number" && Number.isFinite(json.total)
    ? Math.round(json.total * 100)
    : 0;

  return {
    merchant: merchant.length >= 2 ? merchant : null,
    total_kurus: total > 0 && total <= MAX_TOTAL_KURUS ? total : null,
  };
}
