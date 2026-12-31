import { listMoments } from "@/lib/data";
import { member } from "@/lib/route";

const person = (m: { name: string | null; slot: number; joined_at: Date | null }) => ({
  name: m.name ?? "",
  slot: m.slot,
  joined: !!m.joined_at,
});

export const GET = member(async (s) => {
  const set = s.me.joined_at && s.me.name && s.partner.name;
  return { me: person(s.me), partner: person(s.partner), moments: set ? await listMoments(s) : [] };
});
