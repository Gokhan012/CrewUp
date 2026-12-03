import { assertEquals, assertThrows } from "jsr:@std/assert@1";
import {
  attemptPlan,
  buildRequest,
  callWithFallback,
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

Deno.test("plan retries the main model once, then the fallback", () => {
  assertEquals(attemptPlan("main", "lite"), [
    { model: "main", delayMs: 0 },
    { model: "main", delayMs: RETRY_DELAY_MS },
    { model: "lite", delayMs: 0 },
  ]);
  assertEquals(attemptPlan("main", "main").length, 2);
  assertEquals(attemptPlan("main", "").length, 2);
});

function fakeGemini(statuses: Record<string, number[]>) {
  const calls: string[] = [];
  const call = (model: string) => {
    calls.push(model);
    const status = statuses[model].shift()!;
    return Promise.resolve(new Response("{}", { status }));
  };
  return { calls, call };
}

const noSleep = () => Promise.resolve();

Deno.test("busy main model falls back to the lite model", async () => {
  const gemini = fakeGemini({ main: [503, 503], lite: [200] });
  const { model, response } = await callWithFallback(
    attemptPlan("main", "lite"),
    gemini.call,
    noSleep,
  );
  assertEquals(gemini.calls, ["main", "main", "lite"]);
  assertEquals(model, "lite");
  assertEquals(response.status, 200);
});

Deno.test("a successful retry does not touch the fallback", async () => {
  const gemini = fakeGemini({ main: [503, 200], lite: [] });
  const { model } = await callWithFallback(
    attemptPlan("main", "lite"),
    gemini.call,
    noSleep,
  );
  assertEquals(gemini.calls, ["main", "main"]);
  assertEquals(model, "main");
});

Deno.test("quota and bad requests are not retried", async () => {
  for (const status of [429, 400]) {
    const gemini = fakeGemini({ main: [status], lite: [] });
    const { response } = await callWithFallback(
      attemptPlan("main", "lite"),
      gemini.call,
      noSleep,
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
    noSleep,
  );
  assertEquals(model, "lite");
  assertEquals(response.status, 503);
});
