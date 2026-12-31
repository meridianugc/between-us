import { z } from "zod";

/** What one person agrees to share. Written in their own voice, editable before it's sent. */
export const cardSchema = z.object({
  happened: z.string().describe("What happened from their point of view, first person, 1-3 sentences, no accusations"),
  felt: z.string().describe("What they felt, first person, 1-2 sentences"),
  meant: z.string().describe("What they intended or were trying to do, first person, 1-2 sentences"),
  needed: z.string().describe("What they needed or still need, first person, 1-2 sentences"),
});
export type Card = z.infer<typeof cardSchema>;
export const CARD_LIMIT = 1200;

export const reflectionSchema = z.object({
  support: z
    .enum(["none", "relationship", "self"])
    .describe("Whether the writer may be unsafe with their partner, or may hurt themselves"),
  card: cardSchema,
});

const forReader = z.object({
  theyMeant: z.string().describe("What the partner was trying to do, addressed to the reader, 2-3 sentences"),
  theyNeeded: z.string().describe("What the partner needed underneath, addressed to the reader, 1-3 sentences"),
  couldSay: z.string().describe("One natural sentence the reader could say out loud to the partner"),
});
export const bridgeSchema = z.object({
  crossed: z.string().describe("Where what each meant and how it landed came apart, both directions, 2-4 sentences"),
  together: z.string().describe("What they both want, 1-2 sentences"),
  first: forReader.describe("Written to the FIRST person, explaining the SECOND"),
  second: forReader.describe("Written to the SECOND person, explaining the FIRST"),
  tryThis: z.string().describe("One small, concrete thing to try next time, 1-2 sentences"),
});
export type Bridge = z.infer<typeof bridgeSchema>;
