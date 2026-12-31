@AGENTS.md

# Working on Between Us

A private iPhone app for one couple (SwiftUI in `ios/`), with this Next.js project as its backend. Each person writes their side of a disagreement, approves a short card, and once both
have shared, each sees what the other meant and needed. It never judges who was right.

## Rules that must not break
- A person's typed words and private note never reach their partner, on screen or through the AI. `makeBridge` reads approved cards only.
- A new entry, title included, is invisible to the partner until its author shares their card (`moments.shared_at`).
- Nobody sees the other's card until both have approved.
- A `support` flag is shown to its writer only. To the partner it looks like the side isn't finished.
- Free text is stored with `seal()`. Never log it. AI calls keep `zeroDataRetention` on.
- Every API route is wrapped in `member()` (`src/lib/route.ts`). Rules live in `src/lib/service.ts`, not in the app.
- The API sends each person only the half of the reading written for them.
- Once someone has joined, their partner can't change their name or make a link into their side.

## Working on it
- iPhone only, by the owner's choice. Don't add web screens beyond the `/in/[token]` link page.
- iOS: `cd ios && xcodegen generate`. `scripts/testflight.sh` uploads. Raise `CURRENT_PROJECT_VERSION` in `project.yml` each time.
- `scripts/check-api.mts` walks both people through the whole flow against a local server.
- Flow logic is `stepFor` in `src/lib/steps.ts`, pure and tested. Prompts are in `src/lib/prompts.ts`.
- `FAKE_AI=1` gives canned replies locally. "FAIL" or "UNSAFE" in the text triggers the error and support paths.
- Before pushing: `npm run lint && npm run typecheck && npm test`.
- Copy is plain, warm and short. Use "they" for either partner.
