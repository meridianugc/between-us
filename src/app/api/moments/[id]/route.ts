import { getMoment } from "@/lib/data";
import { UserError } from "@/lib/errors";
import { member } from "@/lib/route";
import { deleteMoment, writeSide } from "@/lib/service";

export const GET = member(async (s, _, { id }) => {
  const m = await getMoment(s, id);
  if (!m) throw new UserError("This one's gone. One of you may have deleted it.", 404);
  return m;
});
export const PUT = member((s, input, { id }) => writeSide(s, id, input));
export const DELETE = member((s, _, { id }) => deleteMoment(s, id));
