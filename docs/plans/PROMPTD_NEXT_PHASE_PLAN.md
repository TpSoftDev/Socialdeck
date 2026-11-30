# Prompt'd — Next Phase Implementation Plan (Phases 1–4)

Status: **Draft for review** on branch `Feature---Promptd`.  
Companion HTML page: `docs/plans/promptd-next-phase-plan.html`.  
Figma source of truth: `Socialdeck - Prompt'd` → `🌟 Polished` (`4008:1043`).

> **Approval gate & working rules:** No code changes, no rule deploys, no function deploys, and no commits are part of creating this plan. When implementing, work **one phase and one file at a time**, explain the file before editing, show the exact diff or CLI command for approval, run `dart analyze` / unit tests after each step, and verify before advancing.

---

## 0. Current Baseline & Live Context (`socialdeck-dev`)

Sections 1–10 of `docs/plans/PROMPTD_MATCHUP_IMPLEMENTATION.md` are complete and wired onto live `socialdeck-dev` Firebase:

| Area | Current verified state on `Feature---Promptd` |
|---|---|
| **Backend functions** | `startPromptdGame` and `closePromptdPick` deployed as v2 Node 22 callables in `us-central1` on `socialdeck-dev` (`backend/promptd/firebase.cloud.json`), with `.env.socialdeck-dev` (`PROMPTD_ACCESS_MODE=signed-in`) and public Cloud Run invoker IAM (`roles/run.invoker` → `allUsers` on `startpromptdgame` and `closepromptdpick`). Emulator-only guards removed from both. |
| **Security rules** | `firestore.rules` deployed to `socialdeck-dev` (member reads on `promptdGames`, `matches`, `roundResults`; per-player `picks.{uid}` writes during `picking` before `pickEndsAt`). `storage.rules` allows signed-in reads and owner write/delete on `partySessionsMedia/{partyId}/{userId}/{fileName}`. |
| **Flutter cloud wiring** | `LocalGameplay` gates removed from `local_gameplay.dart`, `party_lobby_page.dart`, `game_preparation_repository.dart`, `promptd_game_repository.dart`, and `promptd_game_provider.dart`. Normal builds (`flutter run` with no local flags) hit live `socialdeck-dev`. |
| **Camera Roll fix** | Native iOS `photo_manager` / `PHImageManager` `SIGSEGV` crash on tapping "Allow Full Access" fixed in `lib/features/decks/shared/camera_roll/camera_roll_page.dart` with an in-flight `_isCheckingPermission` guard (preventing `didChangeAppLifecycleState(resumed)` concurrent re-entry) and `_hasPhotoPermission` guard on `_thumbnailFor`. |
| **Live 4-device test setup** | Verified on live `socialdeck-dev` in party `471993` with host `tpila@iastate.edu` + test accounts `test1@socialdeck-dev.test` through `test4@socialdeck-dev.test` (`onboardingComplete: true`, `homeTutorialComplete: true`, `isSocialdeckPlus: true`), 28/28 real JPEG photos uploaded to `partySessionsMedia/471993/` (7 per player), 4/4 players ready at revision 1, and 5/5 approved AI prompts saved in `parties/471993/aiSetup/current` + unexpired `promptdSessions/{sessionId}`. |
| **Non-negotiable invariant** | The **4-player minimum stays enforced** in `game-start.mjs`, `matchups.mjs` (4–8 players), and `gameplay.mjs` (4, 6, 8). Never lower the backend minimum to 2. |

---

## Phase 1 — Non-Host Navigation on Start Game

### Goal
When the host taps **Start Game** in a Prompt'd lobby, **every party member (host and non-hosts)** transitions together into `PromptdPlayPage(gameId: activeGameId)`, and any player who backgrounds or reopens the app mid-game rejoins the active game automatically.

### Why this comes first
Currently only the host calls `startPromptdGame`, receives `{ gameId }`, and pushes `PromptdPlayPage`. Non-host members stay stranded on `PartyLobbyPage` even after `parties/{partyId}.phase` flips to `'playing'`, blocking any real 4-device test.

### Exact files & changes

1. **`backend/promptd/functions/src/game-start.mjs`**
   - In `GameStartService.start(uid, partyId)`, update `parties/{partyId}` with `activeGameId: gameId` alongside `phase: 'playing'` and `updatedAt: new Date(this.clock())`:
     ```js
     tx.update(pRef, {
       phase: 'playing',
       activeGameId: gameId,
       updatedAt: new Date(this.clock()),
     });
     ```
   - Keep `parties/{partyId}/promptdRuntime/current` unchanged for existing backend consumers.

2. **`firestore.rules` (and `firestore.gameplay-test.rules` for parity)**
   - **Critical rule check:** `validParty(p)` currently restricts keys via:
     `p.keys().hasOnly(['hostId', 'phase', 'revision', 'game', 'memberIds', 'members', 'createdAt', 'updatedAt'])`.
   - If Admin SDK adds `activeGameId` onto `parties/{partyId}` without updating `validParty(p)`, every subsequent client update during `playing` (leaving, kicking, disbanding, or host leaving) will fail with `permission-denied`.
   - Add `'activeGameId'` to `validParty(p)`'s allowed keys with validation:
     - `(!('activeGameId' in p) || p.activeGameId == null || (p.activeGameId is string && p.activeGameId.size() > 0 && p.activeGameId.size() <= 128))`
   - Ensure no client `partyUpdate` transition can set or modify `activeGameId` (only Admin SDK in `startPromptdGame` writes it; all existing `affectedKeys().hasOnly(...)` guards already reject client writes to `activeGameId`).

3. **`lib/features/party/domain/party_models.dart`**
   - Add optional `final String? activeGameId;` to `Party` constructor and `copyWith`.

4. **`lib/features/party/data/party_firestore_mapper.dart`**
   - Parse `activeGameId: data['activeGameId'] as String?` in `PartyFirestoreMapper.fromMap`.
   - Do **not** emit `activeGameId` from client `PartyFirestoreMapper.toMap` (server-owned field).

5. **`lib/features/party/presentation/party_lobby_page.dart`**
   - Extract `_openGameplay(String gameId)` to push `PromptdPlayPage(gameId: gameId)` on `Navigator.of(context, rootNavigator: true)` with the existing `FadeTransition` (`SDeckMotionDuration.normal`, `SDeckMotionCurve.easeIn`).
   - Update `_startGameplay(String partyId)` to call `startPromptdGame`, get `gameId`, and delegate to `_openGameplay(gameId)`.
   - In `build`, when `party.game?.id == 'promptd' && party.phase == PartyPhase.playing && !_rejoinedGame && !_startingGame`:
     - If `party.activeGameId != null && party.activeGameId!.isNotEmpty`: set `_rejoinedGame = true` and schedule `_openGameplay(party.activeGameId!)` for **both host and non-host members**.
     - Fallback for legacy/host-only recovery: if `host && (party.activeGameId == null || party.activeGameId!.isEmpty)`, keep calling `_startGameplay(party.id)`.
   - Reset `_rejoinedGame = false` only if `party.phase == PartyPhase.lobby` (prevents duplicate pushes while still allowing a future rematch in the same lobby if supported later).

### Verification & exit criteria
- Backend unit test in `backend/promptd/functions/test/game-start.test.mjs`: asserts `parties/{partyId}.activeGameId === gameId` after `start()`.
- Firestore rules test: confirms client Leave / Disband succeeds when `activeGameId` is present on `parties/{partyId}`, and confirms clients cannot write `activeGameId`.
- `dart analyze` clean across modified party files.
- Deploy updated `firestore.rules` and `startPromptdGame` (with approval), then verify with 4 simulators that tapping **Start Game** on host opens `PromptdPlayPage` on all 4 devices simultaneously.

---

## Phase 2 — Host In-Game Tutorial Toggle & Synchronized `Skip #/N` Tutorial (per Figma)

### Goal
Match Figma sections `Party - I'm Ready (Host)` (`8057:38948`), `Introduction - No Tutorial` (`8057:38949`), and `Introduction and Tutorial` (`8057:38950`) with a **party-wide, synchronized** tutorial so no player ever splits out of sync with the room.

### Figma design contract
- **Party-wide host toggle:** On the Host's Ready screen (`ReadyPhaseView`), the host sees **"In-Game Tutorial?"** (`"It's helpful for a player's first time."`) with an OFF/ON switch.
- **When OFF (`Introduction - No Tutorial`):** All players see the short fade intro (`Fade Transition` → `"Socialdeck presents..."` → Prompt'd sticker + artwork) and go straight into Round 1 Introduction.
- **When ON (`Introduction and Tutorial`):** All players see the same 3 opening intro frames, then a **40-second synchronized tutorial** together:
  - Top bar: `...` menu on left, solid pill **`Skip #/N`** button on right (group vote counter, e.g. `Skip 2/4`).
  - Body: artwork placeholder, 40-second progress bar + remaining seconds (`40s` → `0s`), and **6 rule slides** separated by fade beats, ending on the finish beat:
    1. `"Here are the rules..."` / `"Quickly summarized."`
    2. `"You get a prompt."` / `"You get a bit of time to read it."`
    3. `"Match it with a card."` / `"Place a card in the middle before time runs out."`
    4. `"Vote for your favorites."` / `"Support other players in their battles or be penalized."`
    5. `"Climb the leaderboard."` / `"Grow in points and see how you stand amongst your peers."`
    6. `"Final Tournament"` / `"Play in a bracket tournament against everyone and earn double points."`
    7. Finish frame: full progress bar + `"Let's get prompting!"`
- **No per-player desync:** Players vote together via `Skip #/N`. Nobody jumps ahead into Round 1 solo while others are still watching; all devices leave tutorial together when the skip vote threshold is met **or** `tutorialEndsAt` expires.

### Existing widgets to reuse (already built in `Prompt'd Dev`)
- `lib/features/promptd/presentation/ready/ready_phase_view.dart` (`ReadyPhaseView`)
- `lib/features/promptd/presentation/introduction/introduction_phase_view.dart` (`IntroductionPhaseView`)
- `lib/features/promptd/presentation/introduction/introduction_tutorial_phase_view.dart` (`IntroductionTutorialPhaseView`)

### Exact data model, backend & Flutter changes

1. **Store the host tutorial toggle on the party**
   - Add `tutorialEnabled` (`bool`, default `false`) on `parties/{partyId}` (preferred as a top-level host-editable field or on `party.game` — **important:** toggling `tutorialEnabled` must **NOT** increment `party.revision` or clear everyone's 7-card hands / Ready state!).
   - Update `firestore.rules` (`validParty` + `hostEdit`) so ONLY the host can toggle `tutorialEnabled` during `phase == 'lobby'` without resetting `revision`.
   - Update `Party` (`party_models.dart`), `PartyFirestoreMapper`, `PartyRepository` / `FirebasePartyRepository`, and `PartyActionsNotifier` with `setTutorialEnabled(String partyId, bool enabled)`.
   - Wire the toggle in the host Ready UI (`ReadyPhaseView` / lobby ready section).

2. **Store tutorial state and skip votes on `promptdGames/{gameId}`**
   - In `backend/promptd/functions/src/game-start.mjs`:
     - Read `tutorialEnabled = Boolean(p.tutorialEnabled)` inside the `start()` transaction.
     - Always store `tutorialEnabled` on `promptdGames/{gameId}`.
     - If `tutorialEnabled === true`:
       - Set `phase: 'tutorial'`, `tutorialStartedAt: new Date(now)`, `tutorialEndsAt: new Date(now + 44000)` (~4s `"Socialdeck presents..."` intro + 40s tutorial), `tutorialSkipVotes: {}`, and `pickEndsAt: null`.
     - If `tutorialEnabled === false`:
       - Keep existing `phase: 'picking'`, `pickEndsAt: new Date(now + 30000)`, `tutorialSkipVotes: {}`.
   - Add `closeTutorial(uid, gameId)` in `GameStartService` + callable `closePromptdTutorial` in `backend/promptd/functions/src/index.mjs` (remember to grant public Cloud Run invoker IAM on deploy or set `invoker: 'public'`):
     - Transactionally verifies `uid` is in `game.playerIds` and `game.phase === 'tutorial'`.
     - Counts valid votes in `game.tutorialSkipVotes` (`playerIds.filter(id => votes[id] === true).length`).
     - When `skipCount >= playerIds.length` (confirm before implementing whether threshold is unanimous `N/N` or majority `ceil(N/2)` — Figma `Skip #/5` shows total party size `N`) **OR** `clock() >= tutorialEndsAt`:
       - Flips `phase: 'picking'` and stamps `pickEndsAt: new Date(clock() + 26000)` (~6s Round 1 intro + 20s picking).
   - Update `firestore.rules` on `promptdGames/{gameId}`:
     - Allow a roster member (`request.auth.uid in resource.data.playerIds`) to update **only** `tutorialSkipVotes.{request.auth.uid} == true` while `resource.data.phase == 'tutorial'`.

3. **Client wiring (`lib/features/promptd/`)**
   - Extend `PromptdGame` (`promptd_game_models.dart`) with `tutorialEnabled`, `tutorialStartedAt`, `tutorialEndsAt`, and `tutorialSkipVotes` (`Map<String, bool>`).
   - Add `voteSkipTutorial(String gameId)` (Firestore update to `tutorialSkipVotes.{uid}: true` + fire `closePromptdTutorial`) and `closeTutorialIfReady(String gameId)` to `PromptdGameRepository` & `PromptdGameActions`.
   - In `PromptdPlayPage`:
     - When `game.phase == 'tutorial'`: render `IntroductionTutorialPhaseView` driven by `tutorialEndsAt` (so all 4 devices stay time-synced to the same slide and countdown), show `Skip ${skipCount}/${playerCount}` on the top-right pill, disable re-tapping once `myUid` has voted, and call `closeTutorialIfReady` when the timer expires.
     - When `game.phase` transitions from `'tutorial'` → `'picking'`: transition smoothly into `RoundIntroductionPhaseView` (Round 1) and start the 20s pick countdown against `game.pickEndsAt`.
     - Reopen/reconnect edge case: reopening during `'tutorial'` computes remaining seconds from `tutorialEndsAt` and resumes at the right slide; reopening during `'picking'` or `'voting'` bypasses the tutorial completely.

### Verification & exit criteria
- Backend unit tests in `game-start.test.mjs`: Tutorial OFF starts in `'picking'`, Tutorial ON starts in `'tutorial'`, partial skip votes keep `'tutorial'`, threshold skip votes or expired `tutorialEndsAt` flips to `'picking'` with a fresh `pickEndsAt`.
- Firestore rules test: player can only flip their own `tutorialSkipVotes.{uid}` key during `'tutorial'` and cannot mutate `phase`, `scores`, or other players' votes.
- Widget tests for `IntroductionTutorialPhaseView` progression, `Skip #/N` counter updates, and mid-tutorial reconnect.
- Live 4-device test of both Tutorial OFF and Tutorial ON + group Skip.

---

## Phase 3 — Round 1–3 Intros, Selecting Card, Edge Cases, Waiting (Free & Socialdeck+), and Voting Introduction (per Figma)

### Goal
Align every screen between Tutorial/Intro and Voting with the exact Figma `🌟 Polished` frames and verify all interactive edge cases across real devices.

### Screen-by-screen checklist against Figma

| Figma Section & Node | Screen / State | Required behavior & codebase check |
|---|---|---|
| `Round 1 Introduction` (`8057:38951`) | Round Announcement → Fade → Opponent Announcement | `"Round 1"` / `"You have 20 seconds to choose and place your card."` → `"You are up against..."` + opponent username(s) and profile photo (`RoundIntroductionPhaseView`). Handle both 2-player pair and 3-player throuple labels cleanly. |
| `Round 2 Introduction` (`8057:39030`) | Round Announcement → Fade → Opponent Announcement | `"Round 2"` / `"Another chance to enter the lead."` → `"You are up against..."` + Round 2 opponent(s). |
| `Round 3 Introduction` (`8057:39031`) | Round Announcement → Fade → Opponent Announcement | `"Round 3"` / `"Earn double points in a bracket tournament. Make it count!"` → `"You are up against..."` / `"Everyone"` (verify copy helper in `RoundIntroductionPhaseView`; full bracket mechanics remain outside this phase). |
| `Selecting Card` (`8057:39085`) | Prompt Reveal → Fade → Choose Card | Show Prompt Reveal beat before `cardListSheet` slides up with the 20s timer and the player's 7 real Firebase Storage cards (`SelectingCardPhaseView`). |
| `Put Card Back Edge Case` (`8057:39086`) | Choose Card drag-and-cancel | Verify dragging a card upward and returning it back to the hand does **not** write `picks.{uid}` or leave a ghost card in the drop slot. |
| `Run Out of Time Edge Case` (`8057:39087`) | Choose Card → Fade → `Time's Up!` | When `pickEndsAt` hits `0` with no card selected, fade out the hand, display `Time's Up!` (clock icon + `"Time's Up!"`), call `closePickIfReady`, and hand off once `phase == 'voting'`. |
| `Waiting after Selecting Card - Free` (`8057:39192`) | Post Card Selection → Fade → `Time's Up!` | For non-Plus users (`isSocialdeckPlus != true`): countdown timer + square artwork + compact bottom target (`imageTarget`), then `Time's Up!` when picking closes. |
| `Waiting after Selecting Card - Socialdeck+` (`8057:39193`) | Post Card Selection → Fade → `Time's Up!` | For Socialdeck+ users (`isSocialdeckPlus == true` on `users/{uid}`): countdown timer + half-height artwork + taller bottom target (`largeImageTarget`), then `Time's Up!` when picking closes. |
| `Voting Introduction` (`8057:39197`) | Fade → Voting Announcement | `"Voting Time!"` / `"Choose your favorite submission for each prompt."` + artwork (`_VotingIntroduction` in `PromptdRoundFlowPage`), fading cleanly into the first match reveal. |

### Exact files likely touched in Phase 3
- `lib/features/promptd/presentation/round/round_introduction_phase_view.dart` (verify Round 1/2/3 subtitles & opponent/throuple copy)
- `lib/features/promptd/presentation/selecting_card/selecting_card_phase_view.dart` (Prompt Reveal beat, Put Card Back drag-cancel verification, `Time's Up!` transition)
- `lib/features/promptd/presentation/waiting/waiting_phase_view.dart` (Free vs Socialdeck+ layout driven by `isSocialdeckPlus` from `profile_data_provider.dart` + `Time's Up!` beat)
- `lib/features/promptd/presentation/promptd_play_page.dart` (wire `isSocialdeckPlus`, Prompt Reveal → Choose Card → Waiting → `Time's Up!` timing)
- `lib/features/promptd/presentation/promptd_round_flow_page.dart` (verify Voting Introduction copy & fade timing)

### Verification & exit criteria
- Widget tests covering Round 1/2/3 intro copy, Put Card Back drag-cancel (zero Firestore writes), Run Out of Time → `Time's Up!`, Free vs Socialdeck+ Waiting layout switching, and Voting Introduction handoff.
- `dart analyze` clean across all modified files.

---

## Phase 4 — Placeholder Prompts & 4-Device Live Validation on `socialdeck-dev`

### Goal
Since Ibrahim's cloud prompt worker (`promptdGameplay` / `promptdRuntimeJobs`) is not deployed yet, standardize clean placeholder prompt labels when `match.promptId` is empty, then run a full end-to-end 4-device validation on real `socialdeck-dev` Firebase.

### Placeholder prompt behavior
- Where `promptd_play_page.dart` and `promptd_vote_handoff.dart` currently fall back to `'Round $round'` when `match.promptId.isEmpty`, display a clear placeholder such as **`Prompt 1`** / **`Prompt 2`** (using the match index within the round, or **`—`** if unavailable) while keeping real prompt text wired first whenever `match.promptId` is non-empty.
- This ensures:
  - Speech bubbles on Prompt Reveal, Selecting Card, Reveal, and Voting have realistic visual structure without faking AI copy.
  - Zero code changes are needed later when Ibrahim's worker starts populating prompt text.

### End-to-end 4-device live validation matrix (`socialdeck-dev`)

Run with 4 signed-in real accounts (e.g. `tpila@iastate.edu` host + `test1`–`test3@socialdeck-dev.test`, or physical iPhone + 3 iOS simulators, with `SOCIALDECK_LOCAL_GAMEPLAY` off):

| # | Test scenario | Expected result |
|---|---|---|
| 1 | **Non-host Start sync** | Host taps **Start Game** → all 4 devices leave the lobby and enter `PromptdPlayPage` simultaneously. |
| 2 | **Tutorial OFF** | Host leaves `In-Game Tutorial?` OFF → all 4 devices play short fade intro → Round 1 Intro → Selecting Card. |
| 3 | **Tutorial ON + full countdown** | Host turns `In-Game Tutorial?` ON → all 4 devices play the 40s 6-slide tutorial in sync → `"Let's get prompting!"` → Round 1 Intro together. |
| 4 | **Tutorial ON + group Skip (`Skip #/4`)** | Players tap `Skip` one by one → counter updates live across all 4 screens → hitting threshold advances all 4 devices into Round 1 Intro together. |
| 5 | **Real Storage card visibility** | All 4 players see their own 7 uploaded `partySessionsMedia` JPEGs on Selecting Card, and see **each other's real uploaded JPEGs** on Reveal and Voting (verifying cross-user Storage reads live). |
| 6 | **Round matching** | In a 4-player room, two disjoint matches (`r1m1`, `r1m2`) are created; each player's Opponent Announcement shows their actual paired opponent, and each pair's cards appear together in Reveal/Voting. |
| 7 | **Put Card Back edge case** | Player drags a card partway up and returns it to hand → no pick written, player can pick another card before timer expires. |
| 8 | **Early pick + Waiting (Free vs Socialdeck+)** | Toggle one test account's `isSocialdeckPlus` to `false` → Free player sees Free Waiting layout, Plus players see Socialdeck+ Waiting layout; once all 4 pick, `closePromptdPick` flips `phase` to `'voting'` early without waiting for 0s. |
| 9 | **Run Out of Time edge case** | Leave 1 player unpicked until `pickEndsAt` expires → shows `Time's Up!`, `closePromptdPick` flips `phase` to `'voting'`, Reveal/Voting renders cleanly with an empty slot for the unpicked player. |
| 10 | **Mid-round reopen & Party cleanup** | Force-close and reopen a non-host device mid-picking → auto-rejoins `PromptdPlayPage` skipping intro/tutorial with the real remaining countdown. Leaving or disbanding the party afterwards succeeds cleanly under `firestore.rules`. |

---

## Explicitly Out of Scope (After Phase 4)

- **Ibrahim's cloud prompt worker:** Generating and writing real AI prompts into `matches/{matchId}` (and supporting 5/7-player odd rosters in `gameplay.mjs`).
- **Firestore vote persistence & scoring:** Writing player votes, server tallying (`finalizedVotes`, `roundResults`), and `backend/leaderboards` scoring.
- **Multi-round server progression & Final Tournament:** Advancing `currentRound` from Round 1 → Round 2 → Round 3 and running the Round 3 bracket tournament.
- **Universal Edge Cases (`8057:39088`):** Host pause/resume game, mid-game player leave/rejoin toast notifications, and host-left-game return to party.
