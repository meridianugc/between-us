// Canned replies for local development and browser tests (FAKE_AI=1). Never used in production.
import type { Bridge, reflectionSchema } from "./schemas";
import type { z } from "zod";

export function reflect(raw: string): z.infer<typeof reflectionSchema> {
  if (raw.includes("FAIL")) throw new Error("fake failure");
  return {
    support: raw.includes("UNSAFE") ? "relationship" : "none",
    card: {
      happened: "I came home late from work and we hardly spoke at dinner.",
      felt: "I felt worn out, and then alone when the room went quiet.",
      meant: "I was trying to get everything finished so the weekend could be ours.",
      needed: "I needed a few minutes to land, and then to know we were okay.",
    },
  };
}

export function bridge(a: string, b: string): Bridge {
  const side = (them: string) => ({
    theyMeant: `${them} went quiet to avoid saying something sharp. It was a way of protecting the evening, even though it didn't feel like that from where you were sitting.`,
    theyNeeded: `${them} needed a sign that you were glad to be home with them.`,
    couldSay: "I went quiet because I was tired, and I missed you today.",
  });
  return {
    crossed: `${a} stayed late to clear the weekend, and it landed as being chosen second. ${b} went quiet to keep the peace, and it landed as being shut out.`,
    together: "You both wanted an easy night together, and you both felt alone in the same room.",
    first: side(b),
    second: side(a),
    tryThis: "When one of you is running late, send a text with a real time. When you get in, take ten minutes together before anything else.",
  };
}
