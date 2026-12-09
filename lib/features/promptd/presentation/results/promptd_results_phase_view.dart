/*-------------------- promptd_results_phase_view.dart ---------------------*/
// Live finalized scores use the same point-results view as the frontend preview.
// Earlier reveal frames retain the voting-results presentation.
// The server display names the outcome. This screen does not.
// A viewer who missed the ballot sees that on the bar, then the same rows.
//
// Usage:
//   PromptdResultsPhaseView(
//     scenario: scenario,
//     results: emptyPromptdResults,
//     display: display,
//     viewerId: uid,
//   )
/*--------------------------------------------------------------------------*/

//-------------------------------- Imports --------------------------------//
import 'package:flutter/material.dart';
import 'package:socialdeck/design_system/index.dart';

import '../../domain/promptd_vote_models.dart';
import 'promptd_point_results_view.dart';

//------------------------ PromptdResultsPhaseView ---------------------------//
class PromptdResultsPhaseView extends StatelessWidget {
  const PromptdResultsPhaseView({
    super.key,
    required this.scenario,
    required this.results,
    this.display,
    this.viewerId,
    this.showVoteMarkers = true,
    this.showFinalScores = true,
    this.showKillReveal = false,
    this.onContinue,
    this.profileFor,
  });

  final PromptdScenario scenario;
  final PromptdRoundResults results;
  final PromptdMatchDisplay? display;
  final String? viewerId;
  final bool showVoteMarkers;
  final bool showFinalScores;
  final bool showKillReveal;
  final VoidCallback? onContinue;

  /// Builds a player's saved profile photo for the point-results faces.
  final Widget Function(String uid)? profileFor;

  bool get _missed =>
      viewerId != null && (display?.missingVoters.contains(viewerId) ?? false);

  @override
  Widget build(BuildContext context) {
    if (showFinalScores && display != null) {
      return SafeArea(
        child: PromptdPointResultsView(
          subtitle: _missed ? "You didn't vote" : 'Round ${scenario.roundNumber}',
          profileFor: profileFor,
          entries: [
            for (var i = 0; i < scenario.submissions.length; i++)
              PromptdPointEntry(
                playerName: scenario.submissions[i].playerId == viewerId && viewerId != null
                    ? 'You'
                    : scenario.submissions[i].playerName ?? '#${scenario.submissions[i].rank}',
                points: results.forSubmission(scenario.submissions[i].id)?.points ?? 0,
                tone: i.isEven ? PromptdPointTone.tangerine : PromptdPointTone.mintGreen,
                cardOnLeft: i.isEven,
                cardImagePath: scenario.submissions[i].imagePath,
                playerId: scenario.submissions[i].playerId,
                announcement: _outcomeLabel(display!.winnerIds.contains(scenario.submissions[i].playerId)),
              ),
            if (viewerId != null && !scenario.submissions.any((s) => s.playerId == viewerId))
              PromptdPointEntry(
                playerName: 'You',
                playerId: viewerId,
                points: results.playerScoreChange,
                layout: PromptdPointLayout.compact,
              ),
          ],
        ),
      );
    }
    final revealed = display != null && (showFinalScores || showKillReveal);

    final winnerIndex = _winnerIndex();

    return ColoredBox(
      color: context.semantic.surface,
      child: SafeArea(
        child: Column(
          children: [
            // Keep the results header fixed.
            SDeckPromptdTopBar(
              round: 'Results',
              opposingPlayer:
                  _missed ? "You didn't vote" : 'Round ${scenario.roundNumber}',
            ),

            // The prompt and results now scroll together.
            Expanded(
              child: SingleChildScrollView(
                key: PageStorageKey<String>('promptd-results-${scenario.id}'),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Padding(
                      padding: const EdgeInsets.all(SDeckSpace.margin16),
                      child: SDeckSpeechBubble(
                        text: scenario.prompt,
                        compact: true,
                      ),
                    ),

                    SDeckVotingResults(
                      entries: [
                        for (var i = 0; i < scenario.submissions.length; i++)
                          _entry(scenario.submissions[i], i),
                      ],
                      winnerIndex: winnerIndex,
                      currentPlayerScoreChange:
                          scenario.submissions.any(
                                (s) => s.playerId == viewerId,
                              )
                              ? null
                              : results.playerScoreChange,
                      revealed: revealed,
                      doubleKill: display?.outcome == 'doubleKill',
                      onFinished: onContinue,
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  int _winnerIndex() {
    final ids = display?.winnerIds ?? const <String>[];

    final index = scenario.submissions.indexWhere(
      (submission) => ids.contains(submission.playerId),
    );

    if (index >= 0) return index;

    return 0;
  }

  SDeckVotingResultEntry _entry(PromptdSubmission submission, int index) {
    final won =
        submission.playerId != null &&
        (display?.winnerIds.contains(submission.playerId) ?? false);

    return SDeckVotingResultEntry(
      rank: submission.playerName ?? '#${submission.rank}',
      pointsAwarded: results.forSubmission(submission.id)?.points,
      color:
          index.isEven
              ? SDeckVoteTargetColor.tangerine
              : SDeckVoteTargetColor.mintGreen,
      cardPosition:
          index.isEven
              ? SDeckVoteTargetCardPosition.left
              : SDeckVoteTargetCardPosition.right,
      cardImagePath: submission.imagePath,
      isCurrentPlayer: viewerId != null && submission.playerId == viewerId,
      outcome: _outcomeLabel(won),
    );
  }

  // The words come from the server outcome.
  // The seat only chooses which line this viewer reads.
  String? _outcomeLabel(bool won) {
    return switch (display?.outcome) {
      'tie' => 'Tie',
      'kill' => won ? 'Killed It' : 'Lost It',
      'doubleKill' => won ? 'Double Kill' : 'Lost It',
      'winner' => won ? 'Winner!' : null,
      _ => null,
    };
  }
}
