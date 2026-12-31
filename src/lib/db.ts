import "server-only";
import { attachDatabasePool } from "@vercel/functions";
import { Pool, type QueryResultRow } from "pg";

let pool: Pool | undefined;

export async function sql<T extends QueryResultRow>(text: string, params: unknown[] = []): Promise<T[]> {
  if (!pool) {
    if (!process.env.DATABASE_URL) throw new Error("DATABASE_URL is not set");
    pool = new Pool({ connectionString: process.env.DATABASE_URL, max: 5, idleTimeoutMillis: 5000 });
    attachDatabasePool(pool);
  }
  return (await pool.query<T>(text, params)).rows;
}
