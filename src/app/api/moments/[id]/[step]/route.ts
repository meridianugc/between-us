import { UserError } from "@/lib/errors";
import { member } from "@/lib/route";
import { addMissing, approveCard, makeBridge, makeCard, markUnderstood } from "@/lib/service";

// The card and bridge steps wait on the AI.
export const maxDuration = 120;

export const POST = member((s, input, { id, step }) => {
  switch (step) {
    case "card":
      return makeCard(s, id);
    case "approve":
      return approveCard(s, id, input);
    case "bridge":
      return makeBridge(s, id);
    case "missing":
      return addMissing(s, id, input);
    case "understood":
      return markUnderstood(s, id);
    default:
      throw new UserError("Not found.", 404);
  }
});
