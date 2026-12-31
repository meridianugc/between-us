import "server-only";
import { UserError } from "./errors";
import { getSession, type Session } from "./session";

type Ctx = { params: Promise<Record<string, string>> };
type Handler = (s: Session, input: Record<string, unknown>, params: Record<string, string>) => Promise<unknown>;

const reply = (body: unknown, status = 200) =>
  Response.json(body, { status, headers: { "Cache-Control": "private, no-store" } });

/** Wraps every API route: checks who's calling, reads the body, and turns errors into plain messages. */
export function member(handler: Handler) {
  return async (request: Request, ctx: Ctx) => {
    try {
      const s = await getSession(request);
      if (!s) return reply({ error: "This link doesn't work anymore. Ask for a new one." }, 401);
      const body: unknown = request.method === "GET" ? {} : await request.json().catch(() => ({}));
      const input = body && typeof body === "object" ? (body as Record<string, unknown>) : {};
      return reply((await handler(s, input, await ctx.params)) ?? { ok: true });
    } catch (e) {
      if (e instanceof UserError) return reply({ error: e.message }, e.status);
      console.error("request failed:", e instanceof Error ? e.message : "unknown");
      return reply({ error: "Something broke on our side. Try again in a minute." }, 500);
    }
  };
}
