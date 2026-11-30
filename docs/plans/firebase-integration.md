# Prompt'd matchups — Firebase integration plan

Status: draft for review on `Feature---Promptd`. No code changes, no deploys, and no commits have been made for real Firebase (`socialdeck-dev`) yet.

This document records what is needed to move the Prompt'd matchup flow (Sections 1–10 of `docs/plans/PROMPTD_MATCHUP_IMPLEMENTATION.md`) from the local Firebase emulators (`demo-socialdeck-gameplay`) onto the real `socialdeck-dev` Firebase project so real devices can play with real uploaded photos and teammates can build on the live schema.

The readable companion page is `docs/plans/firebase-integration.html`.

## Approval gate

Nothing in this plan runs automatically. Before any file edit, rule deploy, or function deploy touches `socialdeck-dev`, the exact diff or CLI command is shown first and must be explicitly approved.

## 1. What will be deployed to `socialdeck-dev`

### Backend functions (`backend/promptd/functions/src/index.mjs`)

Cloud deployment uses `backend/promptd/firebase.cloud.json` (codebase `promptd`, Node 22) via:

```text
firebase deploy --project socialdeck-dev --config backend/promptd/firebase.cloud.json --only functions:promptd
```

Note: `backend/promptd/firebase.cloud.json` runs two predeploy scripts defined in `backend/promptd/package.json`: `check:cloud` and `sync`.

Functions exported in `backend/promptd/functions/src/index.mjs`:

| Function | Role | Current cloud status |
|---|---|---|
| `startPromptdGame` | Validates 4–8 ready players (7 cards each, approved AI setup), creates `promptdGames/{gameId}` and `matches/r{round}m{index}` using `matchups.mjs`, sets `pickEndsAt` (`Start + 30s`: ~10s intros + 20s picking), updates `parties/{partyId}` to `playing`, returns existing `gameId` on reopen | Blocked on cloud by local-emulator-only guard |
| `closePromptdPick` | Transactional server check; flips `promptdGames/{gameId}.phase` from `picking` to `voting` only when all current-round picks are non-empty or `pickEndsAt` has passed | Blocked on cloud by local-emulator-only guard |
| `getPromptdGamePreparation`, `retryPromptdGamePreparation` | Ibrahim's local game preparation status and retry callables | Blocked on cloud by local-emulator-only guard |
| `getPromptConfiguration`, `generatePromptExamples`, `generateNextPrompts`, `submitPromptFeedback` | Existing Prompt'd AI setup callables | Already wired for cloud via `firebase.cloud.json` |

### Firestore rules (`firestore.rules` vs `firestore.gameplay-test.rules`)

| File | Used by | Deploy to `socialdeck-dev`? |
|---|---|---|
| `firestore.rules` | Real Firebase project (`firebase.json`) | **Yes** (`firebase deploy --project socialdeck-dev --only firestore:rules`) |
| `firestore.gameplay-test.rules` | Local emulator only (`firebase.gameplay-test.json`) | **No** (local test harness only) |

What `firestore.rules` adds for `promptdGames/{gameId}` and `matches/{matchId}`:

- Signed-in members in `playerIds` can read the game and its matches.
- A player can update only `picks.{their uid}` while `phase == 'picking'` and `request.time < pickEndsAt`.
- Clients cannot create or delete games/matches, cannot change `players` or `promptId`, and cannot edit another player's pick slot.

### Storage rules (`storage.rules`)

`storage.rules` (referenced by `firebase.json`) already allows:

- Owner write/delete on `partySessionsMedia/{partyId}/{userId}/{fileName}`.
- Signed-in read on `partySessionsMedia/{partyId}/{userId}/{fileName}` so every player in the party can render placed hand cards once links are copied onto `matches/{matchId}.picks`.

No new Storage rule changes are expected for card photo rendering unless testing reveals an undeployed rule drift on `socialdeck-dev`.

## 2. Config and code that still points at local emulators

Every item below currently gates Prompt'd gameplay to local-only mode and must be updated (with approval) before real `socialdeck-dev` play works end-to-end:

### Backend (`backend/promptd/functions/src/index.mjs`)

- `localGameAction` and `closePromptdPick` both throw `failed-precondition` unless `emulator && process.env.GCLOUD_PROJECT === 'demo-socialdeck-gameplay'`.
- `gameplayFirestore()` initializes a secondary Admin app named `'gameplay-phone'` with hardcoded `projectId: 'socialdeck-dev'` to work around the iOS local emulator mismatch (`GoogleService-Info.plist` vs `demo-socialdeck-gameplay`). On real `socialdeck-dev`, default `getFirestore()` already targets `socialdeck-dev`.
- `authorizedUid` in `backend/promptd/functions/src/access.mjs` enforces `PROMPTD_ACCESS_MODE` (defaults to `allowlist` with `PROMPTD_TESTER_UIDS` when not in emulator). Confirm whether gameplay callables should require standard signed-in Firebase Auth (`request.auth.uid`) rather than the AI tester allowlist.

### Flutter app

| File | Current local-only behavior | Change needed for real Firebase |
|---|---|---|
| `lib/config/local_gameplay.dart` | Defines `SOCIALDECK_LOCAL_GAMEPLAY`, `SOCIALDECK_LOCAL_TEST_LOGIN`, `SOCIALDECK_LOCAL_HOST`, `project = 'demo-socialdeck-gameplay'`, and `endpoint(function)` pointing to `http://$host:5201/...` | Keep debug emulator overrides, but add cloud URL resolution (`https://us-central1-socialdeck-dev.cloudfunctions.net/<fn>`) matching `firebase_prompt_ai_repository.dart` |
| `lib/features/party/presentation/party_lobby_page.dart` | `onStart` calls `_startGameplay(party.id)` only when `LocalGameplay.enabled` is true; normal mode calls older `a.startGame(party.id)` (which only sets `party.phase = 'playing'`). Auto-rejoin on `PartyPhase.playing` is also gated on `LocalGameplay.enabled` | Route Prompt'd parties to `_startGameplay` and active-game rejoin on real `socialdeck-dev` as well |
| `lib/features/promptd/data/game_preparation_repository.dart` | Throws if `!LocalGameplay.enabled` and posts only to `LocalGameplay.endpoint(function)` | Support cloud `us-central1-socialdeck-dev.cloudfunctions.net` when `LocalGameplay.enabled` is false |
| `lib/features/promptd/data/promptd_game_repository.dart` | `writePick` and `closePickIfReady` both return early if `!LocalGameplay.enabled`; `closePickIfReady` posts to `LocalGameplay.endpoint('closePromptdPick')` | Allow Firestore pick writes and cloud `closePromptdPick` calls when `LocalGameplay.enabled` is false |
| `lib/features/promptd/providers/promptd_game_provider.dart` | Returns `Stream.value(null)` if `!LocalGameplay.enabled` | Stream `promptdGames/{gameId}` and `matches` on real Firestore as well (Prompt'd Dev uses its own in-memory fixtures separately) |
| `lib/main.dart` & `lib/config/routes/routes.dart` | Only connect emulators / auto-login `host@local.test` / redirect to `/home/party/123456` when `SOCIALDECK_LOCAL_GAMEPLAY` / `SOCIALDECK_LOCAL_TEST_LOGIN` are set | Leave intact for debug emulator testing; normal runs (`flutter run` with no flags) already connect to `socialdeck-dev` |

## 3. Why the minimum player count stays 4

| Layer | File | Current minimum |
|---|---|---|
| Matchup scheduler | `backend/promptd/functions/src/matchups.mjs` | **4 to 8 players** |
| Start callable | `backend/promptd/functions/src/game-start.mjs` | **4 to 8 players** |
| Prompt job | `backend/promptd/functions/src/gameplay.mjs` | **4, 6, or 8 players** (rejects odd rosters and `< 4`) |
| Generic party lobby | `lib/features/party/domain/party_models.dart` | `Party.minPlayers = 2` (lobby UI enables Start at 2, but `startPromptdGame` enforces 4) |
| Prompt'd Flutter UI | `lib/features/promptd/` | No hardcoded minimum; renders 2- or 3-submission matches |

Why we keep 4 instead of lowering to 2:

- Prompt'd rules forbid players inside a match from voting on their own match. With only 2 or 3 players, everyone is in the single match and **zero outside voters** exist.
- Both Ibrahim's prompt job (`gameplay.mjs`) and pair scoring (`backend/leaderboards`) expect at least 4 players.
- Keeping 4 avoids shipping a temporary 2-player workaround onto `Feature---Promptd`.

## 4. Testing plan with 2 physical/local devices and real Storage photos

There is currently no bot-injection button in `Prompt'd Dev` (`lib/dev_tools/promptd_dev_tools_page.dart`) or `Party Dev` (`lib/dev_tools/party_dev_tools_page.dart`), and `backend/promptd/functions/scripts/seed-matchup-local.mjs` is locked to local emulators (`demo-socialdeck-gameplay`, `127.0.0.1:8280`, `127.0.0.1:9299`) with dummy `example.invalid` URLs.

Three ways to run a 4-player test with real uploaded photos:

1. **Recommended on real `socialdeck-dev` — 3 iOS Simulators + 1 physical iPhone (4 real devices, zero bot code)**
   - Open two additional simulators in Xcode Simulator alongside the current simulator + physical iPhone.
   - Sign in with 4 real accounts, join the same party code, pick 7 real photos from decks on each device, ready up, and tap **Start Game**.
   - Verifies real Firebase Storage photo rendering on Selecting Card, Waiting, Reveal, and Voting, plus real multi-device sync across phones.
2. **Alternative on real `socialdeck-dev` — 1 simulator + 1 iPhone + 2 seeded test seats**
   - After deploying rules and functions, use a standalone Firebase Admin helper script (never shipped in app code) to add 2 ready test players with real Storage photo URLs into a chosen test party code so 2 devices can start a 4-player game.
3. **Pre-deploy local option — 1 simulator + 1 physical iPhone on local emulators over Wi-Fi**
   - Run both devices with `--dart-define=SOCIALDECK_LOCAL_GAMEPLAY=true --dart-define=SOCIALDECK_LOCAL_HOST=<Mac-LAN-IP>` alongside 2 seeded players in the local emulator, picking real deck photos uploaded to the local Storage emulator before deploying to `socialdeck-dev`.

## 5. Not yet deployed / outside this transition

These parts are outside the completed Sections 1–10 matchup build and will still be missing on `socialdeck-dev` after deploying matchups:

- **Ibrahim's cloud prompt worker:** `startPromptdGame` currently queues `promptdGameplay/{gameId}` / `promptdRuntimeJobs/{gameId}` only for `[4, 6, 8]` players, leaves `matches/{matchId}.promptId` as `''`, and no deployed cloud worker fills prompt text yet (5- and 7-player prompt generation is not wired in `gameplay.mjs`).
- **Firestore vote persistence:** `PromptdRoundFlowPage` runs the 15-second vote timer and local selection UI, but votes are not written to Firestore or tallied across devices yet.
- **Scoring & `backend/leaderboards`:** `promptdGames/{gameId}.scores` is initialized to zeros, `roundResults/{round}` is empty, and `PromptdPlayPage` passes `emptyPromptdResults` (`0` points, no invented `"Double Kill!"`).
- **Multi-round progression:** Finishing the last match in Round 1 voting currently pops back; advancing `currentRound` from Round 1 to Round 2 is not wired yet.
- **Non-host navigation on Start:** Currently the host's `_startGameplay` opens `PromptdPlayPage`; non-host members in `party_lobby_page.dart` also need a way to read `gameId` and navigate into `PromptdPlayPage` when `party.phase` flips to `playing`.

## 6. Open questions and blockers before deploying

1. **Coordinating `functions:promptd` deploy with Ibrahim:** `backend/promptd/functions/src/index.mjs` deploys all Prompt'd functions together under codebase `promptd`. Confirm with Ibrahim that deploying `backend/promptd/functions` to `socialdeck-dev` won't ship unfinished AI prompt changes or fail `npm run check:cloud`.
2. **Non-host join path on `party_lobby_page.dart`:** Right now only the host's Start button calls `startPromptdGame` and pushes `PromptdPlayPage`, and `parties/{partyId}/promptdRuntime/current` has no client read rule in `firestore.rules`. Before a 4-device live test works for all 4 phones, non-host players need either a readable `activeGameId` field on `parties/{partyId}` (or read permission on `promptdRuntime/current`) plus auto-navigation in `party_lobby_page.dart`.
3. **Auth allowlist on gameplay callables (`access.mjs`):** `authorizedUid` defaults to `allowlist` mode on cloud (`PROMPTD_TESTER_UIDS`). Verify whether `startPromptdGame` and `closePromptdPick` should allow any signed-in party member on `socialdeck-dev` instead of only AI-allowlisted UIDs.
4. **AI setup prerequisite in `startPromptdGame`:** `game-start.mjs` requires a valid, unexpired `parties/{partyId}/aiSetup/current` + `promptdSessions/{sessionId}` with 5 accepted prompts before Start succeeds. Confirm that hosted AI setup (`generatePromptExamples` / `submitPromptFeedback`) is live on `socialdeck-dev` for all test accounts, or whether a non-AI fallback is needed for testing.
5. **Post-Section-10 scoring decision:** Decide with the team whether to extend `backend/leaderboards` to score 3-person throuple matches (rooms of 5 and 7) or leave odd-room rounds unscored.
6. **Local-only files to check before pushing/deploying:** Review `backend/promptd/functions/scripts/patch-functions-config.mjs` (local `firebase-tools@14` emulator workaround in `postinstall`) and `gameplayFirestore()` in `index.mjs` so local emulator workarounds do not interfere with cloud Node 22 deployment.
