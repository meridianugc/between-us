// Walks both people through the whole flow against a running server.
// Usage: npx tsx scripts/check-api.mts http://localhost:3111 <first person's token>   (needs a fresh couple and FAKE_AI=1)
const [base, first] = process.argv.slice(2);
let failed = 0;
const ok = (c: unknown, m: string) => {
  console.log(c ? "ok  " : "FAIL", m);
  if (!c) failed++;
};
// eslint-disable-next-line @typescript-eslint/no-explicit-any
const call = async (token: string, method: string, path: string, body?: object): Promise<{ s: number; b: any; raw: string }> => {
  const r = await fetch(`${base}/api/${path}`, {
    method,
    headers: { Authorization: `Bearer ${token}`, "Content-Type": "application/json" },
    body: method === "GET" ? undefined : JSON.stringify(body ?? {}),
  });
  const raw = await r.text();
  return { s: r.status, b: JSON.parse(raw), raw };
};
const a = (m: string, p: string, b?: object) => call(first, m, p, b);

ok((await call("not-a-real-token", "GET", "home")).s === 401, "strangers are refused");
ok((await a("POST", "moments", { title: "x", text: "long enough text to pass" })).s === 409, "names come first");
await a("POST", "account/names", { me: "Alex", partner: "Sam" });
const old = (await a("POST", "account/invite")).b.token;
const second = (await a("POST", "account/invite")).b.token;
ok((await call(old, "GET", "home")).s === 401, "a newer invite turns off the last");
const b = (m: string, p: string, body?: object) => call(second, m, p, body);
ok((await b("GET", "home")).b.me.joined === false, "partner starts unjoined");
await b("POST", "account/join");
ok((await a("POST", "account/invite")).s === 400, "no new link into a partner who joined");
await a("POST", "account/names", { me: "Alex", partner: "Hacked" });
ok((await a("GET", "home")).b.partner.name === "Sam", "can't rename a partner who joined");

ok((await a("POST", "moments", { title: "Dinner", text: "short" })).s === 400, "short text refused");
const m = (await a("POST", "moments", { title: "Dinner", text: "SECRETRAW FAIL I was working late", secret: "SECRETNOTE" })).b;
ok(m.step === "reflecting", "words saved first");
const at = `moments/${m.id}`;
ok((await a("POST", `${at}/card`)).s === 502 && (await a("GET", at)).b.me.raw.text.includes("SECRETRAW"), "AI failure keeps the words");
await a("PUT", at, { text: "SECRETRAW I was working late", secret: "SECRETNOTE" });
ok((await b("GET", at)).s === 404 && (await b("GET", "home")).b.moments.length === 0, "partner can't see it exists before it's shared");
const [c1, c2] = await Promise.all([a("POST", `${at}/card`), a("POST", `${at}/card`)]);
ok([c1, c2].some((c) => c.b.step === "review"), "card made with two taps at once");
const card = (await a("GET", at)).b.me.card;
ok((await a("POST", `${at}/approve`, { ...card, felt: "EDITEDFELT" })).b.step === "waiting", "approve, then wait");
const peek = await b("GET", at);
ok(peek.b.step === "write" && !/SECRET|EDITEDFELT/.test(peek.raw), "partner sees nothing before sharing");
await b("PUT", at, { text: "UNSAFE SAMRAW he came home late" });
ok((await b("POST", `${at}/card`)).b.step === "support", "support shown to its writer");
const calm = await a("GET", at);
ok(calm.b.step === "waiting" && !/support":"rel|SAMRAW/.test(calm.raw), "flag hidden from the partner");
ok((await b("POST", `${at}/approve`, card)).b.step === "support", "a flagged side can't be shared");
await b("PUT", at, { text: "SAMRAW he came home late again" });
await b("POST", `${at}/card`);
ok((await b("POST", `${at}/approve`, card)).b.step === "building", "both shared");
const read = await b("POST", `${at}/bridge`);
ok(read.b.step === "read" && read.b.bridge.theyMeant.startsWith("Alex") && !read.raw.includes("SECRET"), "Sam reads about Alex");
const mine = await a("GET", at);
ok(mine.b.bridge.theyMeant.startsWith("Sam") && !mine.raw.includes("SAMRAW"), "Alex reads about Sam");
await a("POST", `${at}/understood`);
ok((await b("GET", at)).b.partner.understood, "partner sees it landed");
await b("POST", `${at}/missing`, { more: "I was worried too" });
const stale = (await a("GET", at)).b;
ok(stale.step === "read" && stale.stale && stale.bridge, "old reading stays while the other adds");
await b("POST", `${at}/card`);
await b("POST", `${at}/approve`, card);
ok((await a("POST", `${at}/bridge`)).b.stale === false, "reading updates");
const next = (await a("POST", "account/link")).b.token;
ok((await a("GET", "home")).s === 401 && (await call(next, "GET", "home")).s === 200, "new link signs out the old one");
await call(next, "DELETE", at);
ok((await b("GET", at)).s === 404, "deleted for both");
process.exit(failed ? 1 : 0);
