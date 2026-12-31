import "server-only";
import { open } from "./crypto";
import { sql } from "./db";
import type { Session } from "./session";
import type { Bridge, Card } from "./schemas";
import { statusFor, stepFor, type Step } from "./steps";

type MomentRow = {
  id: string;
  created_by: string;
  title_enc: string;
  created_at: Date;
  version: number;
  bridge_enc: string | null;
  bridge_version: number | null;
};
type SideRow = {
  moment_id: string;
  member_id: string;
  raw_enc: string;
  card_enc: string | null;
  approved: boolean;
  support: string | null;
  understood: boolean;
  revision: number;
};

/** What someone typed. "secret" helps the AI understand but must never reach the card. */
export type Raw = { text: string; secret: string };

export type Moment = {
  id: string;
  title: string;
  mine: boolean;
  createdAt: Date;
  version: number;
  step: Step;
  /** The partner is adding something, so the reading on screen is about to change. */
  stale: boolean;
  /** Never the partner's raw words: only whether they're done, and their approved card. */
  partner: { started: boolean; approved: boolean; understood: boolean; card: Card | null };
  me: { raw: Raw; card: Card | null; support: string | null; understood: boolean; revision: number } | null;
  /** Only the half written for this person. What the partner was told stays with the partner. */
  bridge: (Bridge["first"] & Pick<Bridge, "crossed" | "together" | "tryThis">) | null;
  status: string;
  yourTurn: boolean;
};

function readingFor(slot: number, b: Bridge | null): Moment["bridge"] {
  return b && { ...(slot === 0 ? b.first : b.second), crossed: b.crossed, together: b.together, tryThis: b.tryThis };
}

const json = <T,>(s: string | null) => (s ? (JSON.parse(open(s)) as T) : null);

function toMoment(s: Session, m: MomentRow, sides: SideRow[]): Moment {
  const mine = sides.find((x) => x.moment_id === m.id && x.member_id === s.me.id) ?? null;
  const theirs = sides.find((x) => x.moment_id === m.id && x.member_id === s.partner.id) ?? null;
  const state = (x: SideRow | null) => x && { hasCard: !!x.card_enc, approved: x.approved, support: x.support };
  const step = stepFor({ version: m.version, bridgeVersion: m.bridge_version }, state(mine), state(theirs));
  return {
    id: m.id,
    title: open(m.title_enc),
    mine: m.created_by === s.me.id,
    createdAt: m.created_at,
    version: m.version,
    step,
    stale: m.bridge_version !== null && m.bridge_version !== m.version,
    partner: {
      started: !!theirs,
      approved: !!theirs?.approved,
      understood: !!theirs?.understood,
      card: theirs?.approved && step === "read" ? json<Card>(theirs.card_enc) : null,
    },
    me: mine && {
      raw: json<Raw>(mine.raw_enc)!,
      card: json<Card>(mine.card_enc),
      support: mine.support,
      understood: mine.understood,
      revision: mine.revision,
    },
    bridge: step === "read" ? readingFor(s.me.slot, json<Bridge>(m.bridge_enc)) : null,
    ...statusFor(step, {
      partner: s.partner.name ?? "",
      stale: m.bridge_version !== m.version,
      iUnderstood: !!mine?.understood,
      theyUnderstood: !!theirs?.understood,
    }),
  };
}

export async function listMoments(s: Session): Promise<Moment[]> {
  const [moments, sides] = await Promise.all([
    sql<MomentRow>("select * from moments where couple_id = $1 and (created_by = $2 or shared_at is not null) order by created_at desc limit 100", [
      s.me.couple_id,
      s.me.id,
    ]),
    sql<SideRow>("select s.* from sides s join moments m on m.id = s.moment_id where m.couple_id = $1", [s.me.couple_id]),
  ]);
  return moments.map((m) => toMoment(s, m, sides));
}

const UUID = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;

export async function getMoment(s: Session, id: string): Promise<Moment | null> {
  if (!UUID.test(id)) return null;
  const [moments, sides] = await Promise.all([
    sql<MomentRow>("select * from moments where id = $1 and couple_id = $2 and (created_by = $3 or shared_at is not null)", [
      id,
      s.me.couple_id,
      s.me.id,
    ]),
    sql<SideRow>("select * from sides where moment_id = $1", [id]),
  ]);
  return moments[0] ? toMoment(s, moments[0], sides) : null;
}
