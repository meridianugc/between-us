export type SideState = { hasCard: boolean; approved: boolean; support: string | null } | null;
export type MomentState = { version: number; bridgeVersion: number | null };
export type Step = "write" | "reflecting" | "support" | "review" | "waiting" | "building" | "read";

/** Where one person is in a moment. Pure, so the whole flow can be tested without a database. */
export function stepFor(m: MomentState, mine: SideState, theirs: SideState): Step {
  if (!mine) return "write";
  if (mine.support) return "support";
  if (!mine.hasCard) return "reflecting";
  if (!mine.approved) return "review";
  if (m.bridgeVersion === m.version) return "read";
  if (theirs?.approved) return "building";
  // An older version stays readable while the partner adds to their side.
  return m.bridgeVersion !== null ? "read" : "waiting";
}

/** One line for the list, and whether this person has something to do. */
export function statusFor(
  step: Step,
  o: { partner: string; stale: boolean; iUnderstood: boolean; theyUnderstood: boolean },
): { status: string; yourTurn: boolean } {
  switch (step) {
    case "write":
      return { status: "Your turn to write", yourTurn: true };
    case "reflecting":
    case "review":
      return { status: "Your turn to check your card", yourTurn: true };
    case "support":
      return { status: "Private to you", yourTurn: false };
    case "waiting":
      return { status: `Waiting on ${o.partner}`, yourTurn: false };
    case "building":
      return { status: "Ready to read", yourTurn: true };
    case "read":
      if (o.stale) return { status: `${o.partner} is adding something`, yourTurn: false };
      if (!o.iUnderstood) return { status: "Ready to read", yourTurn: true };
      return { status: o.theyUnderstood ? "You both feel understood" : "Read", yourTurn: false };
  }
}
