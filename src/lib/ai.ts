import "server-only";
import { generateText, Output } from "ai";
import { BRIDGE_SYSTEM, bridgePrompt, REFLECT_SYSTEM, reflectPrompt } from "./prompts";
import { bridgeSchema, reflectionSchema, type Bridge, type Card } from "./schemas";
import { sql } from "./db";
import type { Raw } from "./data";

// Both must be served with zero data retention: https://ai-gateway.vercel.sh/v1/models/endpoints?has_zdr=true
const MODEL = process.env.AI_MODEL ?? "anthropic/claude-opus-5.5";
const BACKUP = "anthropic/claude-sonnet-5.6";
const DAILY_LIMIT = 60;

/** Keeps a bug or a leaked link from running up the bill. */
async function countCall(coupleId: string) {
  const [{ n }] = await sql<{ n: number }>(
    "select count(*)::int n from ai_calls where couple_id = $1 and at > now() - interval '1 day'",
    [coupleId],
  );
  if (n >= DAILY_LIMIT) throw new Error("daily AI limit reached");
  await sql("insert into ai_calls (couple_id) values ($1)", [coupleId]);
}

const options = {
  model: MODEL,
  maxOutputTokens: 6000,
  maxRetries: 1,
  // Only use AI providers that agree not to keep what's sent to them.
  providerOptions: { gateway: { zeroDataRetention: true, models: [BACKUP] } },
};

export async function reflect(coupleId: string, writer: string, partner: string, title: string, raw: Raw) {
  await countCall(coupleId);
  if (process.env.FAKE_AI) return (await import("./fake-ai")).reflect(raw.text);
  const { output } = await generateText({
    ...options,
    abortSignal: AbortSignal.timeout(90_000),
    output: Output.object({ schema: reflectionSchema }),
    system: REFLECT_SYSTEM,
    prompt: reflectPrompt(writer, partner, title, raw),
  });
  return output;
}

export async function bridge(
  coupleId: string,
  title: string,
  first: { name: string; card: Card },
  second: { name: string; card: Card },
): Promise<Bridge> {
  await countCall(coupleId);
  if (process.env.FAKE_AI) return (await import("./fake-ai")).bridge(first.name, second.name);
  const { output } = await generateText({
    ...options,
    abortSignal: AbortSignal.timeout(90_000),
    output: Output.object({ schema: bridgeSchema }),
    system: BRIDGE_SYSTEM,
    prompt: bridgePrompt(title, first, second),
  });
  return output;
}
