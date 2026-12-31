import { beforeAll, describe, expect, it } from "vitest";
import { hashToken, newToken, open, seal } from "../crypto";
import { bridgePrompt, reflectPrompt } from "../prompts";
import { statusFor, stepFor, type SideState } from "../steps";

const side = (o: Partial<NonNullable<SideState>> = {}): SideState => ({ hasCard: true, approved: true, support: null, ...o });

describe("stepFor", () => {
  const fresh = { version: 3, bridgeVersion: null };
  it("walks one person from writing to waiting", () => {
    expect(stepFor(fresh, null, null)).toBe("write");
    expect(stepFor(fresh, side({ hasCard: false, approved: false }), null)).toBe("reflecting");
    expect(stepFor(fresh, side({ approved: false }), side())).toBe("review");
    expect(stepFor(fresh, side(), null)).toBe("waiting");
    expect(stepFor(fresh, side(), side({ approved: false }))).toBe("waiting");
  });
  it("only builds once both have approved", () => {
    expect(stepFor(fresh, side(), side())).toBe("building");
    expect(stepFor({ version: 3, bridgeVersion: 3 }, side(), side())).toBe("read");
  });
  it("shows support to the writer only, and looks like waiting to the partner", () => {
    const flagged = side({ approved: false, support: "relationship" });
    expect(stepFor(fresh, flagged, side())).toBe("support");
    expect(stepFor(fresh, side(), flagged)).toBe("waiting");
  });
  it("keeps the old reading for the partner while the other adds to their side", () => {
    const m = { version: 4, bridgeVersion: 3 };
    expect(stepFor(m, side({ hasCard: false, approved: false }), side())).toBe("reflecting");
    expect(stepFor(m, side(), side({ hasCard: false, approved: false }))).toBe("read");
    expect(stepFor(m, side(), side())).toBe("building");
  });
});

describe("statusFor", () => {
  const o = { partner: "Sam", stale: false, iUnderstood: false, theyUnderstood: false };
  it("never tells the partner why someone is still waiting", () => {
    expect(statusFor("waiting", o)).toEqual({ status: "Waiting on Sam", yourTurn: false });
  });
  it("settles once both feel understood", () => {
    expect(statusFor("read", o).yourTurn).toBe(true);
    expect(statusFor("read", { ...o, iUnderstood: true, theyUnderstood: true }).status).toBe("You both feel understood");
    expect(statusFor("read", { ...o, stale: true }).status).toBe("Sam is adding something");
  });
});

describe("crypto", () => {
  beforeAll(() => void (process.env.DATA_KEY = Buffer.alloc(32, 7).toString("base64")));
  it("round-trips and never repeats", () => {
    const a = seal("I felt hurt 💛");
    expect(open(a)).toBe("I felt hurt 💛");
    expect(a).not.toBe(seal("I felt hurt 💛"));
  });
  it("rejects tampered text", () => {
    const b = Buffer.from(seal("hello"), "base64");
    b[b.length - 1] ^= 1;
    expect(() => open(b.toString("base64"))).toThrow();
  });
  it("makes unguessable tokens", () => {
    expect(newToken()).toHaveLength(32);
    expect(hashToken("x")).toMatch(/^[0-9a-f]{64}$/);
  });
});

describe("prompts", () => {
  it("labels private notes, and leaves the tag out when there are none", () => {
    expect(reflectPrompt("A", "B", "t", { text: "hi", secret: "shh" })).toContain("<private_never_share>\nshh");
    expect(reflectPrompt("A", "B", "t", { text: "hi", secret: "" })).not.toContain("private_never_share");
  });
  it("keeps the two people in order", () => {
    const card = (x: string) => ({ happened: x, felt: x, meant: x, needed: x });
    const p = bridgePrompt("t", { name: "Ann", card: card("aaa") }, { name: "Bo", card: card("bbb") });
    expect(p.indexOf("Ann")).toBeLessThan(p.indexOf("aaa"));
    expect(p.indexOf("aaa")).toBeLessThan(p.indexOf("Bo"));
  });
});
