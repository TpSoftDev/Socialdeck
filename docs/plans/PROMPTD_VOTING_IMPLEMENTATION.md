# Prompt'd voting — implementation plan

Status: draft. Nothing in this file has been coded.

Source of truth for what the player sees: Figma file `nVhjSjMHK9JYvmPOfJJqnw`, Polished page `4008:1043`.
https://www.figma.com/design/nVhjSjMHK9JYvmPOfJJqnw/Socialdeck---Prompt-d?node-id=4008-1043

This plan starts where Thabang's handoff ends and stops where Ibrahim's leaderboard begins. It does not build the leaderboard, the conclusion, or a new design-system component.

## Standing rules

These rules govern all ten phases. They come from `docs/policies/CODING_STYLE_GUIDE.md`, `docs/plans/PROMPTD_MATCHUP_IMPLEMENTATION.md` ("How each file is written" and "Do not"), `docs/plans/DECKS_BACKEND_IMPLEMENTATION_PLAN.md` ("Coding Style & Commenting Standards"), and `docs/plans/PROMPTD_NEXT_PHASE_PLAN.md` (one phase, one file, then check).

1. Follow `docs/policies/CODING_STYLE_GUIDE.md` for formatting, file headers, section comments, and what a comment is allowed to say. Match the headers already used in `lib/features/promptd/presentation/`.
2. Every new or edited file starts with a synthesized header: the file name between dashes, what the file is, why it exists, and a `Usage:` example. A header is not a one-line label.
3. Use the section dividers exactly: `//-------------------------------- Imports --------------------------------//`, `//------------------------------- ClassName ------------------------------//`, and `//*************************** Section Name **********************************//`.
4. A comment says why a guard or constraint is there, and how to call the code. A comment does not repeat the line it sits on. Do not write "Matches Figma", "private constructor", or `// 0 px` when the value is already clear.
5. Domain types and pure rules go in `domain`. Firestore and callables go in `data`. Widgets and providers that draw or watch state go in `presentation`. A widget does not read Firestore. A repository does not build a widget.
6. `ref.watch` is only inside `build()`. `ref.read` is only inside a button or gesture callback.
7. Do not create a new design-system component. Call one that already exists. Do not restyle a screen with one-off colors, fonts, or padding. Use the theme, `SDeckSpace`, `SDeckSize`, `SDeckRadius`, and `SDeckMotionDuration`.
8. One file at a time. Say which phase it belongs to, which layer it sits in, and which existing widget it calls. Show that file, wait for approval, then write it. Run that step's test and stop. Do not send every file for a phase in one message.
9. Do not write a file into the repo before the chat copy has been approved. Run `dart analyze` and the step's test before the next file.

## Where we are

Thabang's live path is about 85 percent of the frames from I'm Ready through the vote handoff. A real game can reach voting. It cannot finish a vote.

| Already live | File |
|---|---|
| Ready, intros, round intros, select, put back, time's up, free and Plus waiting | `lib/features/promptd/presentation/` |
| Phase becomes `voting`, one match is handed to the round flow | `promptd_play_page.dart`, `promptd_vote_handoff.dart` |
| Reveal stages for two cards and three | `promptd_vote_models.dart`, `promptd_scenario_reveal_view.dart` |
| A local vote tap and a local 15-second timer | `promptd_round_flow_page.dart`, `promptd_voting_phase_view.dart` |
| Outcome words, including tie, kill, and Double Kill | `promptd_vote_models.dart`, `promptd_results_phase_view.dart` |
| Point bands, bracket reveal, Final Two words, conclusion | Presentational only. Dev tools open them. |

| Blocks every outcome | File |
|---|---|
| The live page always passes `emptyPromptdResults` | `promptd_play_page.dart` |
| No vote write | `promptd_game_repository.dart`, `promptd_game_actions_provider.dart` |
| `finalizedVotes` cannot be read or written by a client | `firestore.rules` |
| `currentRound` stays 1 | `backend/promptd/functions/src/game-start.mjs` |

Ibrahim's `finalizeRound` in `backend/leaderboards/src/finalize.js` reads `finalizedVotes/{round}` with `status: 'finalized'` and `matches[].sides` of length 2. `calculateRound` in `backend/leaderboards/src/scoring.js` rejects three sides. Thabang owns how a 5- or 7-player room becomes those pairs, using the Figma throuple (`8062:42785`). The phone still shows three players. Ibrahim adapts his scorer to the pair document Thabang writes. He does not decide the collapse.

## Rules for every phase

- Call `SDeckPromptdTopBar`, `SDeckSpeechBubble`, `SDeckVoteTarget`, `SDeckVotingKillReveal`, and `SDeckVotingResults`. Do not add another card row.
- Remove `PromptdSubmissionBand` from the live reveal and vote once `SDeckVoteTarget` is fed the same data.
- Remove the Material icons in `promptd_results_phase_view.dart` from the live path. The point rows carry Winner, Tie, Killed It, and Eliminated.
- One file at a time. Explain it, show it, wait, then write it.
- Do not deploy to `socialdeck-dev` until that phase's test is named and approved.
- The 4-player minimum stays. Odd rooms stay 5 or 7, with one throuple.

## Shared vote document

The server owns the result. A phone writes only its own ballot.

```text
promptdGames/{gameId}
  phase: voting
  currentRound
  voteEndsAt
  matches/{matchId}
    votes.{uid}: submission player id, or absent
    voteLocked: true once voteEndsAt has passed or every eligible voter has a vote

promptdGames/{gameId}/roundBallots/{round}
  matches.{matchId}.votes.{uid}
  eligibleVoters.{matchId}: uids not in that match
  lockedAt

promptdGames/{gameId}/finalizedVotes/{round}
  status: open, then finalized
  gameId, round
  matches: pair sides for every room, including 5 and 7 after Thabang's collapse
  display: the full result the phones render, including a throuple
```

`roundBallots` is the live tally. `finalizedVotes` is the handoff. Clients may update only `votes.{their uid}` while `phase == voting`, `request.time < voteEndsAt`, and they are eligible for that match. They cannot write `display`, `status`, or another uid.

## Phases

### Phase A — Contract check, no UI

Confirm with Ibrahim that `finalizeRound` still requires `players[]`, `status: 'playing'`, and `lastScoredRound + 1`. Do not reshape Thabang's `playerIds` / `phase` document to match that from the client.

Exit: a written note of the two shapes, and which fields the voting server will fill in `finalizedVotes.matches` for pairs only.

Depends on: nothing.

### Phase B — Persist one vote

Add `castPromptdVote` beside `closePromptdPick` in `backend/promptd/functions/src/index.mjs` and `game-start.mjs`. The transaction checks eligibility, the clock, and that the chosen id is a player in that match. It writes `votes.{uid}` on the match and on `roundBallots`.

`promptd_game_repository.dart` calls it. `promptd_game_provider.dart` streams those votes. `promptd_play_page.dart` stops keeping the selection only in widget state.

Exit: two phones vote on one match in the emulator. A player in the match is rejected. A second uid cannot overwrite the first.

Depends on: Phase A only for the field names. The write itself does not call `finalizeRound`.

### Phase C — Replace the custom row

`promptd_voting_phase_view.dart` and `promptd_scenario_reveal_view.dart` render `SDeckVoteTarget` for each submission. Delete the live use of `promptd_submission_band.dart`. Keep the reveal order already in `PromptdRevealStage`: blank, prompt, minimized, first card, transition, second card, third card, finished.

Selected, unselected, and "you" use the states already on `SDeckVoteTarget`. Spacing comes from `SDeckSpace`. The 170–230 height clamp and the raw `16` padding go away.

Exit: a pair and a throuple in Prompt'd Dev match the vote-row frames. No Material icon on that screen.

Depends on: Phase B, so the selected id is the saved ballot.

### Phase D — Close the vote

`closePromptdVote` runs when every eligible voter has a ballot, or `voteEndsAt` has passed. The server sets `voteLocked`. A missing ballot is the Figma "Player Didn't Vote" state (`8062:42361`). It is not a failure.

`voteEndsAt` is one server timestamp, set to 15 seconds when the match becomes the current vote. Phones only display the seconds left.

Exit: a room where one voter never taps still finalizes. A tap after `voteEndsAt` is rejected.

Depends on: Phase B.

### Phase E — One result, four sets, two seats

The server writes `finalizedVotes/{round}.display` for the current match. The phone picks a screen from that object. It does not decide the winner locally.

| Figma | Node | Who sees it |
|---|---|---|
| Voted for the winner, or the loser | `8062:41854` | A voter |
| Winning opponent, losing opponent | same | A player in the match |
| Tie, other voter, both opponents | `8062:41853` | As named |
| Kill, opponent won the kill, opponent lost it | `8062:41852` | As named |
| Did not vote, then the same result | `8062:41260` | A voter with no ballot |

Point rows are `SDeckVotingResults` fed by `display`. `promptd_point_results_view.dart` is not the live screen unless it is rebuilt on that component. The Material icons in `promptd_results_phase_view.dart` are not on this path.

Kill motion stays `SDeckVotingKillReveal`, started only when `display` says kill.

Exit: the same `display` document renders the voter screen and the opponent screen on two phones.

Depends on: Phase C and Phase D.

### Phase F — Change a vote

Figma `8057:39199`. While `voteLocked` is false and `request.time < voteEndsAt`, `castPromptdVote` may replace `votes.{uid}`. The other phones see the highlight move. After the lock, the call is rejected.

Exit: a voter changes once, then the clock ends, and the first choice is not what gets counted.

Depends on: Phase B and Phase D.

### Phase G — Throuple

`8062:42785`. Three `SDeckVoteTarget` rows. The reveal already has `thirdCard`. Double Kill is a value on `display`, not a guess in the widget. The phone keeps three players. Phase J is where those three become pair sides for Ibrahim.

Exit: a five-player fixture shows three cards, three choices, and a Double Kill only when `display` says `doubleKill`.

Depends on: Phase C and Phase E.

### Phase H — Rounds 1, 2, and 3

When every match in `currentRound` has a locked result, the server increments `currentRound`, sets `phase` back to `picking`, and sets the next `pickEndsAt`. Round 3's voting intro is `8062:44872`: "Climb the bracket to win the final tournament for double points!" The bracket repeats `8067:44877` for as many matches as the round has. After the last one, `8067:44878` is Final Two, using `PromptdAnnouncementView`.

The server does not build the leaderboard.

Exit: a four-player game finishes round 1 voting and opens round 2 picking with a new `pickEndsAt`. Round 3 shows the bracket sentence.

Depends on: Phase E. Phase G for a five-player room.

### Phase I — Edges

Each one is a test on the emulator before it is called done.

- Two ballots in one transaction. Both land, or one retries. Neither is lost.
- A vote that arrives after `voteEndsAt` does not change `display`.
- The app is killed mid-vote and reopened. The saved ballot is selected. The clock is `voteEndsAt`, not a new 15 seconds.
- Every eligible voter picks the same card. The result is still the winner / loser pair, not a special screen.
- The host leaves. `party_policy.dart` already promotes or closes. The vote server keeps the roster from `playerIds` frozen at start. A new join does not enter this game.
- A player who was in the match cannot vote. A player who disconnects and returns can, until the lock.
- A 5- or 7-player round reaches `calculateRound` only after Thabang's collapse has written pair sides. The phone still shows the throuple.

Depends on: Phase D, Phase F, and Phase H.

### Phase I.V — Visual fidelity

Measure every voting screen against its Figma frame on the Polished page (`4008:1043`). Matching the component is not enough. Spacing, type size, and color values have to match the frame. Fix any drift in the existing shared components and the Prompt'd screens that call them. Do not invent a new component.

| Screen | Node |
|---|---|
| Voting intro | `8057:39197` |
| Reveal and vote | `8057:39200` |
| Change a vote | `8057:39199` |
| Winner or loser | `8062:41854` |
| Tie | `8062:41853` |
| Kill | `8062:41852` |
| Didn't vote | `8062:41260` |
| Throuple | `8062:42785` |
| Round 3 bracket intro | `8062:44872` |
| Bracket sets | `8067:44877` |
| Final Two | `8067:44878` |

Exit: each screen above has been measured, and any spacing, type size, or color that differed from the frame has been corrected.

Depends on: Phases C through H, because those screens have to exist before they can be measured.

### Phase J — Ibrahim's handoff

Thabang writes `finalizedVotes/{round}` for every room size. `status` is `finalized`. `matches[].sides` is length 2. Rooms of 4, 6, and 8 are already pairs. Rooms of 5 and 7 are collapsed into pairs by a rule Thabang chooses, aligned with the Figma throuple (`8062:42785`). `display` still has the three players, so the phone does not change. The phone does not call `finalizeRound`. Ibrahim's function remains the only writer of `roundResults`, and he changes it to read the pair document Thabang produces.

Exit: a 4-player round and a 5-player round both have pair sides in `finalizedVotes`. The 5-player phone still shows three vote rows.

Depends on: Phase A, Phase E, Phase G, and Phase H.

## Testing strategy

Tests are written with the code, or before it, as standing rule 9 requires. A phase is not done when only the automated tests pass. After those tests, the same phase is walked by hand on four iOS simulators running the latest code: iPhone 16, iPhone 16 Pro, iPhone 16 Plus, and iPhone 16 Pro Max. That walk checks the Figma screens for the phase and the edge cases a person can trigger. It is in addition to the automated tests below.

Phase A has no player screen. Its manual step is reading the written contract note. Phases B through J each end with the four-simulator walk.

### Unit tests

Follow `test/features/promptd/promptd_handoff_test.dart`: a Dart `test()` over pure functions and fixtures, no Firebase.

- Domain vote models: eligible voter, locked ballot, winner, loser, tie, kill, Double Kill, and a missing ballot. Attaches to Phases B, D, E, and G.
- Odd-room pairing: a 5-player room and a 7-player room collapse into pair sides, and the phone payload still has three players. Attaches to Phases G and J.

### Widget tests

Follow the widget cases in `promptd_handoff_test.dart`: pump one screen, then assert the shared widget that should be on it.

One test per state: voting intro, reveal, vote, each outcome set, the throuple's third card, Double Kill, a changed vote, didn't-vote, the Round 3 bracket sentence, and Final Two. Attaches to Phases C, E, F, G, and H.

### Integration tests

A repository test that casts a vote, reads it back from the same game stream, and sees a replaced vote before the lock. The backend is the same in-memory transaction style as `backend/promptd/functions/test/game-start.test.mjs`, called through `promptd_game_repository.dart`. Attaches to Phases B and F.

### Backend tests

Follow `game-start.test.mjs`: `node:test`, a fake Firestore transaction, and `assert`.

- A vote locks when every eligible voter has a ballot, and when `voteEndsAt` has passed. A later vote is rejected. Attaches to Phase D.
- A locked round advances `currentRound` and sets the next `pickEndsAt`. Attaches to Phase H.
- The four outcome sets (winner or loser, tie, kill, and no vote) are written on `display` from the ballots. Attaches to Phase E.

### Manual emulator check

After the automated tests for that phase, run the four simulators on the latest code.

| Phase | What the four phones walk |
|---|---|
| A | No screen. Read the contract note only. |
| B | Two phones save a vote. A player in the match is rejected. |
| C | The vote row matches the Figma `SDeckVoteTarget` frame, pair and throuple. |
| D | One phone never taps. The vote still closes. A late tap does nothing. |
| E | Voter and opponent see the same result. Walk winner, loser, tie, kill, and no vote. |
| F | One phone changes a vote. The other phones show the new highlight. After the lock, the change is refused. |
| G | Five players. Three cards, three choices, Double Kill only when `display` says so. |
| H | Round 1 voting opens round 2 picking. Round 3 shows the bracket sentence, then Final Two. |
| I | Kill the app mid-vote and reopen. Two votes at once. The host leaves. A player in the match cannot vote. |
| I.V | Each voting screen matches its Figma frame in spacing, type size, and color. |
| J | A 4-player room and a 5-player room both show pair sides in `finalizedVotes`. The 5-player phone still shows three rows. |

## What this plan does not do

- Leaderboard screens `8062:41848` through `8062:41851`, and `8067:45020`.
- Game Over and the conclusion, `8067:45019` and `8067:45021`.
- Prompt text. Ibrahim still fills `promptId`.
- A new design-system component.
- Editing `backend/leaderboards` in this plan. Ibrahim adapts that scorer to Thabang's pair document.
