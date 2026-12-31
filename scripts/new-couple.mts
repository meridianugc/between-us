// Prints the SQL that creates a couple, and the first person's private link path.
// Usage: npx tsx scripts/new-couple.mts "First name"
import { createHash, randomBytes } from "node:crypto";
const token = process.env.TOKEN ?? randomBytes(24).toString("base64url");
const hash = createHash("sha256").update(token).digest("hex");
const name = (process.argv[2] ?? "").replaceAll("'", "''");
console.log(
  `with c as (insert into couples default values returning id) insert into members (couple_id, slot, name, token_hash, joined_at) select id, 0, nullif('${name}', ''), '${hash}', now() from c union all select id, 1, null, null, null from c;`,
);
console.error(token);
