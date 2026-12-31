import { UserError } from "@/lib/errors";
import { member } from "@/lib/route";
import { invitePartner, join, replaceMyLink, saveNames } from "@/lib/service";

export const POST = member((s, input, { step }) => {
  switch (step) {
    case "join":
      return join(s);
    case "names":
      return saveNames(s, input);
    case "invite":
      return invitePartner(s);
    case "link":
      return replaceMyLink(s);
    default:
      throw new UserError("Not found.", 404);
  }
});
