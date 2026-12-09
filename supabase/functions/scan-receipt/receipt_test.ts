import { assertEquals, assertThrows } from "jsr:@std/assert@1";
import {
  attemptPlan,
  type Budget,
  buildRequest,
  callWithFallback,
  type Clock,
  outputText,
  parseResult,
  RETRY_DELAY_MS,
} from "./receipt.ts";

Deno.test("request carries the image, the schema and no storage", () => {
  const body = buildRequest("gemini-3.8-flash", "QUJD", "image/jpeg");
  assertEquals(body.model, "gemini-3.8-flash");
  assertEquals(body.store, false);
  assertEquals(body.input[1], {
    type: "image",
    data: "QUJD",
    mime_type: "image/jpeg",
  });
  assertEquals(body.response_format.schema.required, ["merchant", "total"]);
});

Deno.test("output text comes from the last model_output step", () => {
  const interaction = {
    status: "completed",
    steps: [
      { type: "thought", content: [{ type: "text", text: "thinking" }] },
      {
        type: "model_output",
        content: [{ type: "text", text: '{"merchant":"Migros","total":104.1}' }],
      },
    ],
  };
  assertEquals(outputText(interaction), '{"merchant":"Migros","total":104.1}');
  assertEquals(outputText({ steps: [] }), null);
  assertEquals(outputText(null), null);
});

Deno.test("total becomes kuruş without float drift", () => {
  assertEquals(parseResult('{"merchant":"Migros","total":104.1}'), {
    merchant: "Migros",
    total_kurus: 10410,
  });
  assertEquals(parseResult('{"merchant":"Kafe","total":0.29}').total_kurus, 29);
  assertEquals(
    parseResult('{"merchant":"Otel","total":1234.5}').total_kurus,
    123450,
  );
});

Deno.test("unknown or out-of-range values become null", () => {
  assertEquals(parseResult('{"merchant":"","total":0}'), {
    merchant: null,
    total_kurus: null,
  });
  assertEquals(parseResult('{"merchant":"X","total":-5}'), {
    merchant: null,
    total_kurus: null,
  });
  assertEquals(
    parseResult('{"merchant":"Galeri","total":2000000}').total_kurus,
    null,
  );
  assertEquals(
    parseResult('{"merchant":"Kafe","total":"104,10"}').total_kurus,
    null,
  );
});

Deno.test("fenced JSON is accepted, garbage throws", () => {
  assertEquals(
    parseResult('```json\n{"merchant":"Bim","total":12}\n```').total_kurus,
    1200,
  );
  assertThrows(() => parseResult("not json"));
});

Deno.test("long names are cut to the title limit", () => {
  const long = "Ç".repeat(80);
  assertEquals(
    Array.from(parseResult(`{"merchant":"${long}","total":1}`).merchant!)
      .length,
    60,
  );
});

Deno.test("plan tries the fallback before retrying the main model", () => {
  assertEquals(attemptPlan("main", "lite"), [
    { model: "main", delayMs: 0 },
    { model: "lite", delayMs: 0 },
    { model: "main", delayMs: RETRY_DELAY_MS },
  ]);
  assertEquals(attemptPlan("main", "main").length, 2);
  assertEquals(attemptPlan("main", "").length, 2);
});

function fakeGemini(statuses: Record<string, (number | "hang")[]>) {
  const calls: string[] = [];
  const call = (model: string, signal: AbortSignal) => {
    calls.push(model);
    const status = statuses[model].shift()!;
    if (status === "hang") {
      return new Promise<Response>((_, reject) =>
        signal.addEventListener("abort", () => reject(signal.reason))
      );
    }
    return Promise.resolve(new Response("{}", { status }));
  };
  return { calls, call };
}

function fakeClock(stepMs = 0): Clock {
  let t = 0;
  return {
    now: () => (t += stepMs),
    sleep: () => Promise.resolve(),
  };
}

const fast: Budget = { attemptMs: 20, totalMs: 25_000 };

Deno.test("busy main model falls back to the lite model", async () => {
  const gemini = fakeGemini({ main: [503], lite: [200] });
  const { model, response } = await callWithFallback(
    attemptPlan("main", "lite"),
    gemini.call,
    fakeClock(),
    fast,
  );
  assertEquals(gemini.calls, ["main", "lite"]);
  assertEquals(model, "lite");
  assertEquals(response.status, 200);
});

Deno.test("a model that hangs is abandoned for the next one", async () => {
  const gemini = fakeGemini({ main: ["hang"], lite: [200] });
  const { model, response } = await callWithFallback(
    attemptPlan("main", "lite"),
    gemini.call,
    fakeClock(),
    fast,
  );
  assertEquals(gemini.calls, ["main", "lite"]);
  assertEquals(model, "lite");
  assertEquals(response.status, 200);
});

Deno.test("when every model hangs the answer is a timeout", async () => {
  const gemini = fakeGemini({ main: ["hang", "hang"], lite: ["hang"] });
  const { response } = await callWithFallback(
    attemptPlan("main", "lite"),
    gemini.call,
    fakeClock(),
    fast,
  );
  assertEquals(gemini.calls, ["main", "lite", "main"]);
  assertEquals(response.status, 504);
});

Deno.test("no new attempt starts once the time budget is spent", async () => {
  const gemini = fakeGemini({ main: [503, 200], lite: [503] });
  const { response } = await callWithFallback(
    attemptPlan("main", "lite"),
    gemini.call,
    fakeClock(9_000),
    fast,
  );
  assertEquals(gemini.calls, ["main", "lite"]);
  assertEquals(response.status, 503);
});

Deno.test("a successful fallback does not retry the main model", async () => {
  const gemini = fakeGemini({ main: [503], lite: [200] });
  await callWithFallback(
    attemptPlan("main", "lite"),
    gemini.call,
    fakeClock(),
    fast,
  );
  assertEquals(gemini.calls, ["main", "lite"]);
});

Deno.test("quota and bad requests are not retried", async () => {
  for (const status of [429, 400]) {
    const gemini = fakeGemini({ main: [status], lite: [] });
    const { response } = await callWithFallback(
      attemptPlan("main", "lite"),
      gemini.call,
      fakeClock(),
      fast,
    );
    assertEquals(gemini.calls, ["main"]);
    assertEquals(response.status, status);
  }
});

Deno.test("when every model is busy the last answer is returned", async () => {
  const gemini = fakeGemini({ main: [503, 500], lite: [503] });
  const { model, response } = await callWithFallback(
    attemptPlan("main", "lite"),
    gemini.call,
    fakeClock(),
    fast,
  );
  assertEquals(model, "main");
  assertEquals(response.status, 500);
});
