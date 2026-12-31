import "server-only";
import { hashToken } from "./crypto";
import { sql } from "./db";
import { UserError } from "./errors";

export type Member = { id: string; couple_id: string; slot: number; name: string | null; joined_at: Date | null };
export type Session = { me: Member; partner: Member };
export type ReadySession = { me: Member & { name: string }; partner: Member & { name: string } };

export async function getSession(request: Request): Promise<Session | null> {
  const token = request.headers.get("authorization")?.match(/^Bearer ([\w-]{8,100})$/)?.[1];
  if (!token) return null;
  const rows = await sql<Member>(
    `select m.id, m.couple_id, m.slot, m.name, m.joined_at from members m
     where m.couple_id = (select couple_id from members where token_hash = $1)
     order by (m.token_hash is not distinct from $1) desc`,
    [hashToken(token)],
  );
  return rows.length === 2 ? { me: rows[0], partner: rows[1] } : null;
}

/** For anything beyond set-up: the person has joined and both names are known. */
export function ready(s: Session): ReadySession {
  if (!s.me.joined_at || !s.me.name || !s.partner.name) throw new UserError("Finish setting up first.", 409);
  return s as ReadySession;
}
