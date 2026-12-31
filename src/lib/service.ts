import "server-only";
import { bridge, reflect } from "./ai";
import { hashToken, newToken, open, seal } from "./crypto";
import { getMoment, type Moment, type Raw } from "./data";
import { sql } from "./db";
import { CARD_LIMIT, cardSchema, type Card } from "./schemas";
import { UserError } from "./errors";
import { ready, type Session } from "./session";

const RAW_LIMIT = 8000;
type Input = Record<string, unknown>;
const text = (f: Input, k: string) => (typeof f[k] === "string" ? f[k].trim() : "");

async function load(session: Session, id: string) {
  const s = ready(session);
  const m = await getMoment(s, id);
  if (!m) throw new UserError("This one's gone. One of you may have deleted it.", 404);
  return { s, m };
}

const fresh = async (s: Session, id: string): Promise<Moment> => (await load(s, id)).m;

/** Saves the person's words. The card is written afterwards, so nothing typed is ever lost to an AI error. */
async function saveSide(momentId: string, memberId: string, raw: Raw) {
  await sql(
    `insert into sides (moment_id, member_id, raw_enc) values ($1, $2, $3)
     on conflict (moment_id, member_id) do update set raw_enc = excluded.raw_enc, card_enc = null, approved = false,
       support = null, understood = false, building_since = null, revision = sides.revision + 1`,
    [momentId, memberId, seal(JSON.stringify(raw))],
  );
  await sql("update moments set version = version + 1, building_since = null where id = $1", [momentId]);
  await sql("update sides set understood = false where moment_id = $1", [momentId]);
}

function readSide(f: Input): Raw {
  const raw = { text: text(f, "text"), secret: text(f, "secret") };
  if (raw.text.length < 20) throw new UserError("Write a little more so there's enough to work with.");
  if (raw.text.length + raw.secret.length > RAW_LIMIT)
    throw new UserError("That's a bit too long. Trim it to the parts that matter most.");
  return raw;
}

export async function startMoment(session: Session, f: Input): Promise<Moment> {
  const s = ready(session);
  const title = text(f, "title").slice(0, 80);
  if (!title) throw new UserError("Give it a short name so you both know which one it is.");
  const raw = readSide(f);
  const [row] = await sql<{ id: string }>(
    "insert into moments (couple_id, created_by, title_enc) values ($1, $2, $3) returning id",
    [s.me.couple_id, s.me.id, seal(title)],
  );
  await saveSide(row.id, s.me.id, raw);
  return fresh(s, row.id);
}

export async function writeSide(session: Session, id: string, f: Input): Promise<Moment> {
  const { s, m } = await load(session, id);
  await saveSide(m.id, s.me.id, readSide(f));
  return fresh(s, id);
}

/** After reading, someone says what was missed. It joins their own words and goes through the same check. */
export async function addMissing(session: Session, id: string, f: Input): Promise<Moment> {
  const { s, m } = await load(session, id);
  const more = text(f, "more");
  if (more.length < 5 || !m.me) throw new UserError("Say what's missing first.");
  const raw = { ...m.me.raw, text: `${m.me.raw.text}\n\nWhat was still missing after we both read it: ${more}` };
  if (raw.text.length + raw.secret.length > RAW_LIMIT) throw new UserError("There's no room left on this one. Start a new one for this part.");
  await saveSide(m.id, s.me.id, raw);
  return fresh(s, id);
}

/** Turns the raw words into a card. Safe to call twice: only one call at a time does the work. */
export async function makeCard(session: Session, id: string): Promise<Moment> {
  const { s, m } = await load(session, id);
  if (m.step !== "reflecting" || !m.me) return m;
  const claimed = await sql(
    `update sides set building_since = now() where moment_id = $1 and member_id = $2 and revision = $3
       and card_enc is null and (building_since is null or building_since < now() - interval '2 minutes') returning 1`,
    [m.id, s.me.id, m.me.revision],
  );
  if (!claimed.length) return m;
  try {
    const r = await reflect(s.me.couple_id, s.me.name, s.partner.name, m.title, m.me.raw);
    await sql(
      `update sides set card_enc = $4, support = $5, building_since = null
       where moment_id = $1 and member_id = $2 and revision = $3`,
      [m.id, s.me.id, m.me.revision, seal(JSON.stringify(r.card)), r.support === "none" ? null : r.support],
    );
  } catch (e) {
    console.error("makeCard failed:", e instanceof Error ? e.message : "unknown");
    await sql("update sides set building_since = null where moment_id = $1 and member_id = $2", [m.id, s.me.id]);
    throw new UserError("That didn't go through. Your words are saved.", 502);
  }
  return fresh(s, id);
}

export async function approveCard(session: Session, id: string, f: Input): Promise<Moment> {
  const { s, m } = await load(session, id);
  if (m.step !== "review" || !m.me) return m;
  const parsed = cardSchema.safeParse(Object.fromEntries(Object.keys(cardSchema.shape).map((k) => [k, text(f, k)])));
  if (!parsed.success) throw new UserError("Something went wrong reading your card. Try again.");
  if (Object.values(parsed.data).some((v) => v.length > CARD_LIMIT)) throw new UserError("One of the parts is too long.");
  if (!Object.values(parsed.data).some(Boolean)) throw new UserError("Your card is empty.");
  await sql(
    "update sides set card_enc = $4, approved = true where moment_id = $1 and member_id = $2 and revision = $3 and support is null",
    [m.id, s.me.id, m.me.revision, seal(JSON.stringify(parsed.data))],
  );
  await sql(
    `update moments set shared_at = coalesce(shared_at, now()) where id = $1
       and exists (select 1 from sides where moment_id = $1 and member_id = created_by and approved)`,
    [m.id],
  );
  return fresh(s, id);
}

/** Builds the shared reading from the two approved cards. The raw words are never read here. */
export async function makeBridge(session: Session, id: string): Promise<Moment> {
  const { s, m } = await load(session, id);
  if (m.step !== "building") return m;
  const claimed = await sql(
    `update moments set building_since = now() where id = $1 and version = $2
       and (building_since is null or building_since < now() - interval '2 minutes') returning 1`,
    [m.id, m.version],
  );
  if (!claimed.length) return m;
  try {
    const cards = await sql<{ slot: number; card_enc: string }>(
      `select mb.slot, s.card_enc from sides s join members mb on mb.id = s.member_id
       where s.moment_id = $1 and s.approved order by mb.slot`,
      [m.id],
    );
    if (cards.length !== 2) throw new Error("both cards are needed");
    const people = [s.me, s.partner].sort((a, b) => a.slot - b.slot);
    const [first, second] = cards.map((c, i) => ({ name: people[i].name!, card: JSON.parse(open(c.card_enc)) as Card }));
    const result = await bridge(s.me.couple_id, m.title, first, second);
    await sql(
      "update moments set bridge_enc = $3, bridge_version = $2, building_since = null where id = $1 and version = $2",
      [m.id, m.version, seal(JSON.stringify(result))],
    );
  } catch (e) {
    console.error("makeBridge failed:", e instanceof Error ? e.message : "unknown");
    await sql("update moments set building_since = null where id = $1 and version = $2", [m.id, m.version]);
    throw new UserError("That didn't go through. Both of your cards are saved.", 502);
  }
  return fresh(s, id);
}

export async function markUnderstood(session: Session, id: string): Promise<Moment> {
  const { s, m } = await load(session, id);
  if (m.step === "read" && !m.stale)
    await sql("update sides set understood = true where moment_id = $1 and member_id = $2", [m.id, s.me.id]);
  return fresh(s, id);
}

export async function deleteMoment(session: Session, id: string): Promise<void> {
  const { s, m } = await load(session, id);
  await sql("delete from moments where id = $1 and couple_id = $2", [m.id, s.me.couple_id]);
}

export async function saveNames(s: Session, f: Input): Promise<void> {
  const me = text(f, "me").slice(0, 30);
  const partner = text(f, "partner").slice(0, 30);
  if (!me || (!s.partner.joined_at && !partner)) throw new UserError("Add both names.");
  await sql("update members set name = $2 where id = $1", [s.me.id, me]);
  // Once someone has joined, only they can change their own name.
  if (!s.partner.joined_at) await sql("update members set name = $2 where id = $1", [s.partner.id, partner]);
}

/** The partner's first tap. From here on, only they can change their name or link. */
export async function join(s: Session): Promise<void> {
  await sql("update members set joined_at = now() where id = $1 and joined_at is null", [s.me.id]);
}

/** A fresh private link for the partner. Only works until they've joined, so it can't be used to get into their side. */
export async function invitePartner(session: Session): Promise<{ token: string }> {
  const s = ready(session);
  const token = newToken();
  const done = await sql("update members set token_hash = $2 where id = $1 and joined_at is null returning 1", [
    s.partner.id,
    hashToken(token),
  ]);
  if (!done.length) throw new UserError(`${s.partner.name} is already here.`);
  return { token };
}

/** Replaces this person's own link and signs out every other device. */
export async function replaceMyLink(s: Session): Promise<{ token: string }> {
  const token = newToken();
  await sql("update members set token_hash = $2 where id = $1", [s.me.id, hashToken(token)]);
  return { token };
}
