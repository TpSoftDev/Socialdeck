# Prompt'd matchups — implementation plan

Status: Sections 1 through 10 implemented (local emulator + Prompt'd Dev). Post-Section-10 three-person scoring decision remains open.

This is the source of truth for building the gameplay stretch from Start through the handoff to voting. Read it before editing. Do one numbered section, test that section, and stop. Do not start the next section in the same change.

The product picture is `docs/promptd-matchups.html`. If this file and that page disagree, this file wins for how to build, and the HTML page wins for what the player sees. Update both in the same change so they stay together.

## How to use this file

1. Read "How each file is written", "Do not", and "Design system" before proposing any code.
2. Implement only the section marked current. Leave later sections alone.
3. One file per step. Explain it, show it in chat, wait for approval, then write it.
4. Prove the section the way that section says to test it.
5. Show the result and wait. Do not continue because the next section looks small.
6. If a screen needs a visual that is not already a widget in this file, stop and ask. Do not invent a component, a color, a spacing value, or a layout.

## How each file is written

This is the rule for every file in this work. It is not optional, and it applies to the next session the same way it applies now.

Follow `docs/policies/CODING_STYLE_GUIDE.md` for formatting, file headers, section comments, and what a comment is allowed to say. Match the headers already used in `lib/features/promptd/presentation/`. A comment says why the code is there and how to use it. A comment does not repeat the line it sits on.

Use the feature layout that already exists. Domain types and pure rules go in `domain`. Firestore and callables go in `data`. Widgets and providers that draw or watch state go in `presentation`. A widget does not read Firestore. A repository does not build a widget. Do not put game state in the lobby page's `setState`.

Before a file is created or edited:

1. Say which section this step belongs to, in one or two sentences.
2. Say what this file is for, which layer it sits in, and which existing widget it calls.
3. Show the code in the chat, one file only.
4. Stop. Do not write the file into the project yet.
5. Wait until the review says the file is understood and approved.
6. Only then put that file in the repo.
7. Run the test for that step, show what happened, and stop again.

A message that contains the whole section, or several files, is wrong. Split it. If a step needs two files, the second file waits until the first one is approved.

## Do not

- Do not create a new design-system component. Call one that already exists.
- Do not restyle a screen with one-off colors, fonts, or padding. Use the theme, `SDeckSpace`, `SDeckSize`, `SDeckRadius`, and `SDeckMotionDuration`.
- Do not generate prompt text. Ibrahim's work fills `promptId`. The screen only displays the text it is given.
- Do not calculate points, wins, or places during sections 1 through 10. Pair scoring already exists in `backend/leaderboards`. Three-person scoring is tentative and is decided after section 10.
- Do not treat the Figma numbers +145, +20, and voter +20 as a formula. They are drawn on the Double Kill screen and are not in the scoring rules yet.
- Do not edit `backend/leaderboards` in this build.
- Do not replace the party lobby with Phoung's ready screen. The lobby is the live ready check.
- Do not open the real lobby path until section 8. Sections 1 through 6 stay inside Prompt'd Dev.
- Do not require four physical players to test. Use the fixture, then the fake room, and only then the emulator.
- Do not write another player's photo slot. A phone writes one field: its own pick.
- Do not store the game on the party document. The party keeps a pointer. The game has its own id.
- Do not write a file into the repo before the chat copy of that file has been approved.
- Do not send a long message that holds every file for a section. One file, then wait.
- Do not skip the file header, the section comments, or the layer split described in "How each file is written".

## Why this shape

The room is 4 to 8 players and 1 to 5 rounds. Two or three people are not a game, because nobody is left outside the match to vote. A throuple is allowed only beside at least one pair.

Figma, in the section "Round 1/2 - Throuple Set (Odd Number Parties)", shows three people in one match. The game map calls the vote step "Reveal/Vote Sets (x Number of Pairs/Throuple)". Sitting a player out was considered and rejected. Everyone places a card every round.

| Players | Matches | Shape |
|---|---|---|
| 4 | 2 | 2 pairs |
| 5 | 2 | 1 pair + 1 throuple |
| 6 | 3 | 3 pairs |
| 7 | 3 | 2 pairs + 1 throuple |
| 8 | 4 | 4 pairs |

The people in a match cannot vote on it. Everyone else can. A room of 8 puts six voters on a pair, which is the top of the existing pair scoring table.

Pairs come from the circle method. Start freezes seat order. One seat stays. The others step one place each round. Lines are drawn straight across. For eight players the five rounds are:

| Round | Matches |
|---|---|
| 1 | 1–8, 2–7, 3–6, 4–5 |
| 2 | 1–7, 8–6, 2–5, 3–4 |
| 3 | 1–6, 7–5, 8–4, 2–3 |
| 4 | 1–5, 6–4, 7–3, 8–2 |
| 5 | 1–4, 5–3, 6–2, 7–8 |

A room of 6 can go five rounds with no repeat. A room of 4 only has three possible opponents, so rounds 4 and 5 repeat rounds 1 and 2. That limit is math, not a bug.

For five or seven players the same circle runs, and the leftover person joins the pair that reuses the oldest meetings. That match becomes the throuple. With five players a repeat is forced on round 2, because the three have already all played each other. With seven players the repeats can wait until round 5.

One prompt is used per match. A throuple does not get three prompts. All three players read the same words.

The pick clock is one server timestamp, `pickEndsAt`. Phones draw the seconds left. They do not start their own 20 seconds. The round closes when every slot is filled or that time arrives. The vote screen already counts 15 seconds on the phone. Leave that vote timer alone in this work. It is not `pickEndsAt`.

## Who owns what

| Work | Owner |
|---|---|
| Matches, `pickEndsAt`, each player's photo slot, closing the pick, opening voting with the match list | This plan |
| Prompt words and `promptId` | Ibrahim |
| Vote totals, points, wins, places, Double Kill math | Scoring |
| Pair and throuple pictures already built | Phoung, for pick and wait. Laura and the vote views, for reveal onward |

## Design system

Build screens by calling widgets that already exist. Feature code may pass data into those widgets. Feature code may not draw a new card, button, timer, bubble, or top bar.

Call these, and do not wrap them in a lookalike:

| Need | Call |
|---|---|
| Prompt'd top bar, round label, opponent line, pause, more | `SDeckPromptdTopBar` |
| Prompt text | `SDeckSpeechBubble` |
| The clock | `SDeckTimer` with `SDeckTimerType` |
| The seven-card hand, selection, timer on the sheet | `SDeckCardListSheet` and `SDeckCardListEntry` |
| A single playing card | `SDeckPlayingCard` |
| A vote row | `SDeckVoteTarget` |
| Kill and Double Kill reveal | `SDeckVotingKillReveal` |
| Point rows that already exist | `SDeckVotingResults`, `SDeckVotingPointBar` |
| Empty profile | `SDeckProfileCardPlaceholder` |
| Empty image | `SDeckVisualPlaceholder` |
| Buttons | `SDeckSolidButton`, `SDeckOutlineButton`, or `SDeckTextButton` |
| Errors | `SDeckToast` |
| Fades | `SDeckMotionDuration` and `SDeckMotionCurve` |
| Gaps and type | `SDeckSpace`, `SDeckSize`, theme text and color |

Phoung's screens already compose those widgets. Wire data into the screens. Do not rebuild the screens.

| Screen | File | What this plan feeds it |
|---|---|---|
| Round introduction | `lib/features/promptd/presentation/round/round_introduction_phase_view.dart` | Round title, body, opponent line |
| Selecting a card | `lib/features/promptd/presentation/round/selecting_card_phase_view.dart` | Prompt, opponent line, timer text, the seven `SDeckCardListEntry` photos |
| Time's up and put-back | The same selecting view, plus the dev pages that already drive it | Timer type `alert`, empty or filled slot |
| Waiting | `waiting_free_phase_view.dart` and `waiting_plus_phase_view.dart` | Opponent line, and when to leave |
| Vote stack | `promptd_voting_phase_view.dart` | A `PromptdScenario` whose `submissions` list is 2 or 3 |
| Card reveal before the vote | `promptd_scenario_reveal_view.dart` | The same list. Today it only reveals index 0 and index 1 |
| Points | `promptd_point_results_view.dart` | Opened after voting. This plan does not fill the numbers |

`RoundIntroductionPhaseView` has one `opponentName` and one profile. `SelectingCardPhaseView` has one `opposingPlayer` string. For a throuple, pass both names through that existing string, for example "Cal and Dana", until Figma shows a second profile photo. If the design shows two profile cards and these widgets only have one slot, stop and ask. Do not add a second profile widget first.

`SDeckCardListSheet.designCards` are placeholders. Pass real `SDeckCardListEntry` values with `imagePath`. Do not make a second sheet.

`PromptdVotingPhaseView` already lays out `scenario.submissions.length` rows, so three cards can stack without a new vote row. `PromptdScenarioRevealView` cannot reveal a third card yet. Section 9 adds a third stage by extending the existing stage enum and the existing card widget. It does not draw a new card.

If a Figma frame needs something that is not in the table above and not inside the feature file that already matches that frame, stop. Ask whether it is in Figma. The designer decides. Then come back to this file.

## What is already true in the app

- The party lobby stores members, ready, and the seven uploaded photos. Hands are private. Storage files are `partySessionsMedia/{partyId}/{uid}/{cardId}.jpg`. Other players can read the file once they have the link. They cannot read the hand document.
- Start, when `LocalGameplay.enabled` is on, calls `GamePreparationRepository.call('startPromptdGame', partyId)` from `party_lobby_page.dart`. That flips the party to playing and starts Ibrahim's prompt job. It does not create matches, it does not set `pickEndsAt`, and it does not navigate.
- Prompt'd Dev, `lib/dev_tools/promptd_dev_tools_page.dart`, opens Phoung's screens with `tpsoftdev` and placeholder cards. Those routes live under the prompt dev routes in `lib/config/routes/routes.dart`.
- `PromptdRoundFlowPage` plays reveal, a local 15-second vote timer, and results. Nothing in the app constructs it yet.
- `PromptdOutcome.doubleKill` and the label "Double Kill!" already exist on the results view. The points behind that label are not computed here.
- Live Firestore, project `socialdeck-dev`, has parties, hands, and `aiSetup/current`. It has no `promptdGames` documents. `promptdGameplay` is Ibrahim's prompt job, not this match document.

## State

Add one Riverpod provider beside `lib/features/party/providers/`. The lobby page's `setState` does not hold the round.

The provider exposes, for the signed-in player:

- game id, party id, round number, round count
- phase: picking or voting
- `pickEndsAt`
- this player's match: the other player names, the prompt text it was given, and the slots
- this player's seven card image links
- the ordered list of matches for the handoff, once the round closes

Pages watch the provider and set the flags on Phoung's widgets. The widgets stay presentational.

Until section 7, the provider is backed by an in-memory fixture, not Firestore. Dev buttons choose "pair room" or "throuple room".

## Database

Created by the server when Start succeeds. The client does not invent match ids.

```text
parties/{partyId}
  phase: playing
  promptdRuntime/current
    gameId
    currentRound

promptdGames/{gameId}
  partyId
  playerIds          frozen seat order, 4 to 8
  roundAmount        1 to 5, copied from the party
  currentRound
  phase              picking, then voting
  pickEndsAt
  scores             present so scoring can fill them later. This plan writes zeros.
  matches/{matchId}
    round
    players          2 ids, or 3 ids
    promptId
    picks
      {uid}: image url, or empty
  roundResults/{round}
    left empty for scoring
```

Why a new game id: a second game in the same room must not erase the first, and unused prompts stay on the party. Why matches are separate documents: each phone writes only its own slot, so eight players are not writing one shared document. Why the hand stays private: the chosen link is copied onto the match, which is what the other phones are allowed to read at reveal.

Rules to add with section 7:

- A signed-in member can read the game and the matches.
- A player can update only `picks.{their uid}` while phase is picking and the server time is before `pickEndsAt`.
- A player cannot change `players`, `promptId`, or another uid's pick.
- Clients cannot create the game or the matches.

## Sections

Each section lists the change, why it is separate, and the test that must pass before the next section starts.

### 1. The match fixture

Create the in-memory pair and the in-memory throuple. No widgets yet beyond a dev button that shows the names and the slot counts.

Why first: every later screen reads this same object. If the shape changes later, the screens drift.

Test: in Prompt'd Dev, the pair shows two names and two slots. The throuple shows three names and three slots. No network.

### 2. Round introduction

Point `RoundIntroductionPhaseView` at the fixture. Remove the default `tpsoftdev` from the path under test. A pair passes one name. A throuple passes both names in the existing `opponentName` string.

Why: this is the first screen after Start in Figma, and it is the check that a throuple is visible before any card code exists.

Test: dev round 1 and round 2. Pair copy is one person. Throuple copy is two people. Round 3 stays the existing tournament intro and is not part of this section.

### 3. Selecting a card

Feed `SelectingCardPhaseView` seven fixture image paths through `SDeckCardListEntry`. The clock reads seconds left until a fixture `pickEndsAt`, formatted into the string `SDeckTimer` already takes. Choosing a card sets that player's slot. Putting the card back clears that slot and no other slot.

Why: the sheet already animates. The missing piece is real entries and a clock that is not the literal `"20"`.

Test: on one phone in Prompt'd Dev, place a card, put it back, and place it again. The other fixture slots do not change. The prompt and the opponent line match section 2.

### 4. Time's up

When the fixture end time is reached, the existing time's-up state shows. `SDeckTimerType.alert` is the timer type already used by the run-out dev page. A filled slot stays filled. An empty slot stays empty.

Why: Figma has this edge on the selecting screen, and the widget already has `showTimesUp`.

Test: let the fixture clock expire with no card, then again after a card is placed. The screen matches the existing run-out dev animation, with the fixture photos instead of placeholders.

### 5. Waiting

After a successful place, show `WaitingFreePhaseView` or `WaitingPlusPhaseView` with the same opponent line. The page stays until the fixture phase becomes voting. It does not navigate because the local animation finished.

Why: Figma waits for the whole room. One phone finishing early must not open voting.

Test: place a card while the other fixture slots are still empty. The app stays on waiting. Flip the fixture to closed. Waiting leaves.

### 6. The fake room

One dev action runs the path: fixture start, section 2, section 3, section 5, then a payload. The phone is one player. The other players are fixture documents whose slots are already filled, so the round can close. Do this twice: four players, all pairs; five players, one throuple.

The payload is the ordered matches. Each match has player ids, `promptId`, and the image links that were placed. Empty links stay empty. This payload is not sent to a server.

Why: this is the full client path without Firebase, which is the gate before any rules or lobby work.

Test: four-player run ends with two matches of two links. Five-player run ends with one match of two links and one match of three links. Restart the dev path and the fixture resets.

### 7. Firestore

Add the server write that creates the game and the matches when Start succeeds, using the circle method in this file. Add the rules in the Database section. The provider reads those documents instead of the fixture when a flag says so. The phone writes only its pick.

Seed the local emulator with four ready players and seven image links each, three of them already placed, matching section 6. A fifth seed player is added only for the throuple run.

Why: the client path is already proven. This section only swaps the fixture for documents.

Test: emulator only. Inspect `promptdGames/{gameId}` and the match documents. A write to another uid's slot fails. A write after `pickEndsAt` fails. The dev path from section 6 still works with the fixture flag off the emulator, so the two backends do not break each other.

### 8. The lobby

From the party lobby Start button, after `startPromptdGame` returns, open the introduction screens that already exist, then the round introduction from section 2, then selecting, then waiting. The provider is the emulator game, not the dev fixture.

Why: this is the first time the real app flow is involved. The screens are unchanged from the sections that already passed.

Test: one phone, local emulator, seeded room of four. Walk lobby to waiting without opening Prompt'd Dev. Repeat the seed with five players and confirm one match has three players.

### 9. Handoff

When the provider phase is voting, open `PromptdRoundFlowPage` with the payload from section 6. Extend `PromptdRevealStage` so a third submission is revealed with the same `PromptdSubmissionBand` the first two already use. Do not draw a new card. Do not change the 15-second vote timer. Do not compute points. The existing results view may show "Double Kill!" only when the result object it is given already says `PromptdOutcome.doubleKill`.

Why: Figma reveals three cards one at a time, then stacks them. The vote stack already supports three rows. The reveal does not.

Test: the four-player payload reveals two cards and stacks two. The five-player throuple reveals three cards and stacks three. Points on that screen stay whatever the result object already contained. This plan does not invent them.

### 10. Edge cases

Do these one at a time. Each one must pass on the emulator path from section 8 before the next starts.

- Reopen during the 20 seconds. The clock shows the time left until the stored `pickEndsAt`, not a new 20.
- Kill the network, restore it, and land on the same phase.
- Rooms of 4, 6, and 8 produce only pairs. Rooms of 5 and 7 produce exactly one throuple.
- A player who never places a card is an empty slot in the voting payload.
- Three-person points stay tentative. Do not edit the scorer here. After this section, decide whether to extend it or leave a round that contains a throuple unscored.

## Testing map

| Sections | Where | Players |
|---|---|---|
| 1–6 | Prompt'd Dev, one phone, fixture | Fake 4, then fake 5 |
| 7 | Emulator documents and rules | Seeded 4, then seeded 5 |
| 8–10 | Lobby path on the emulator | Seeded 4, then seeded 5, then 6, 7, and 8 for the shape check |

Widget tests are added only where a timer or a third card is easy to get wrong: seconds left from `pickEndsAt`, and reveal stage count equal to the submission count. Looking at the screen is still required. A widget test does not replace Prompt'd Dev.

Local emulator flags already exist. `SOCIALDECK_LOCAL_GAMEPLAY` connects Start to `startPromptdGame` and the local emulators. `SOCIALDECK_LOCAL_TEST_LOGIN` signs into the seeded demo host. Read `backend/promptd/GAMEPLAY_LOCAL.md` before section 7. Do not point this work at `socialdeck-dev` production data.

## Open point

Tentative, decided after section 10. Their scorer accepts two people per match. A round of 5 or 7 has one match of three, so that whole round cannot be sent to their scorer yet. Rooms of 4, 6, and 8 can use their scoring as written.

This build does not change `backend/leaderboards`. Sections 1 through 10 show the match, the cards, and the votes. A three-person result may be displayed only when a result object was already supplied. The Figma figures +145, +20, +20, and voter +20 are not calculated.

After section 10, choose one: extend their scorer so a match can have three people, or leave odd-room rounds unscored. That choice is outside sections 1 through 10.

## Current section

Sections 1 through 10 are complete. Pending post-Section-10 decision: extend `backend/leaderboards` for three-person throuple matches or leave odd-room rounds unscored.
