/*------------------------ promptd_vote_handoff.dart ------------------------*/
// Turns one placed match from the round payload into the PromptdScenario
// that PromptdRoundFlowPage expects. Preserves 2 slots for a pair and 3
// slots for a throuple. Does not invent prompt text or compute points.
//
// Usage:
//   promptdScenarioFromMatch(
//     match: match,
//     roundNumber: 1,
//     matchIndex: 0,
//     brightness: Theme.of(context).brightness,
//   )
/*--------------------------------------------------------------------------*/

//-------------------------------- Imports --------------------------------//
import 'package:flutter/material.dart';
import 'package:socialdeck/design_system/index.dart';
import 'package:socialdeck/features/promptd/domain/promptd_room_fixture.dart';
import 'package:socialdeck/features/promptd/domain/promptd_vote_models.dart';

//-------------------------- promptdPromptLabel ----------------------------//
/// Real prompt text when the worker has filled [promptId]. Otherwise
/// Prompt 1, Prompt 2, and so on. A missing match index is a dash.
String promptdPromptLabel({
  required String promptId,
  required int matchIndex,
}) {
  if (promptId.isNotEmpty) return promptId;
  if (matchIndex < 0) return '—';
  return 'Prompt ${matchIndex + 1}';
}

//-------------------------- promptdScenarioFromMatch -----------------------//
/// Builds a [PromptdScenario] for one placed match (2 or 3 submissions).
PromptdScenario promptdScenarioFromMatch({
  required PromptdPlacedMatch match,
  required int roundNumber,
  required int matchIndex,
  required Brightness brightness,
  Map<String, String> playerNames = const {},
}) {
  final colors = <Color>[
    SDeckBrandColors.tangerine(brightness),
    SDeckBrandColors.mintGreen(brightness),
    SDeckBrandColors.skyBlue(brightness),
  ];

  final id = match.promptId.isEmpty
      ? 'r${roundNumber}m${matchIndex + 1}'
      : match.promptId;

  return PromptdScenario(
    id: id,
    prompt: promptdPromptLabel(
      promptId: match.promptId,
      matchIndex: matchIndex,
    ),
    roundNumber: roundNumber,
    submissions: [
      for (var i = 0; i < match.slots.length; i++)
        PromptdSubmission(
          id: match.slots[i].playerId,
          rank: i + 1,
          color: colors[i % colors.length],
          imagePath: match.slots[i].imagePath,
          playerId: match.slots[i].playerId,
          playerName:
              playerNames[match.slots[i].playerId] ?? match.slots[i].playerName,
        ),
    ],
  );
}

//--------------------------- emptyPromptdResults ---------------------------//
/// Uncomputed results placeholder so PromptdRoundFlowPage shows zero points
/// and no invented outcomes until scoring supplies real results.
const PromptdRoundResults emptyPromptdResults = PromptdRoundResults(
  entries: [],
  winningSubmissionIds: [],
  playerScoreChange: 0,
);
