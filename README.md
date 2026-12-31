# Between Us

Two people each write their side of a disagreement, and the app helps each understand what the other meant and needed.
The iPhone app is in `ios/`. This folder is its backend.

## Run it locally
1. Create a Postgres database and load `db/schema.sql`.
2. In `.env.local` set `DATABASE_URL`, `DATA_KEY` (`openssl rand -base64 32`) and `FAKE_AI=1`.
3. `npx tsx scripts/new-couple.mts "Your name"` prints the SQL to run and your private code.
4. `npm run dev`, then run the app with `BETWEENUS_URL` and `BETWEENUS_TOKEN` set in its scheme (debug builds only).

## Production
Runs on Vercel with Neon Postgres. AI goes through Vercel AI Gateway, which signs in by itself on Vercel.
Set `DATABASE_URL` and `DATA_KEY`. Losing `DATA_KEY` makes everything already written unreadable.
