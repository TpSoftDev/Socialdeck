/*--------------------- promptd_voting_phase_view.dart ---------------------*/
// The live vote screen for one match. The bar and the prompt bubble are
// the shared Prompt'd pieces. Each submission is SDeckVoteTarget, the
// shared vote row. A tap still reports the chosen submission id.
//
// Usage:
//   PromptdVotingPhaseView(
//     scenario: scenario,
//     remainingSeconds: 15,
//     onVoteSelected: (id) {},
//   )
/*--------------------------------------------------------------------------*/

//-------------------------------- Imports --------------------------------//
import 'package:flutter/material.dart';
import 'package:socialdeck/design_system/index.dart';

import '../../domain/promptd_vote_models.dart';

//------------------------- PromptdVotingPhaseView ---------------------------//
class PromptdVotingPhaseView extends StatelessWidget {
  const PromptdVotingPhaseView({
    super.key,
    required this.scenario,
    required this.remainingSeconds,
    this.selectedSubmissionId,
    this.voteCounts = const {},
    this.voterIds = const {},
    this.profileFor,
    this.revealVotes = false,
    this.votingLocked = false,
    this.currentPlayerId,
    this.onVoteSelected,
    this.onPause,
    this.onMore,
  });

  final PromptdScenario scenario;
  final int remainingSeconds;
  final String? selectedSubmissionId;
  final Map<String, int> voteCounts;

  /// Voter ids for each submission, in reveal order. Used with [profileFor].
  final Map<String, List<String>> voterIds;

  /// Builds a player's saved profile photo. Null keeps the checker.
  final Widget Function(String uid)? profileFor;

  final bool revealVotes;
  final bool votingLocked;
  final String? currentPlayerId;

  final ValueChanged<String>? onVoteSelected;
  final VoidCallback? onPause;
  final VoidCallback? onMore;

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: context.semantic.surface,
      child: SafeArea(
        child: Column(
          children: [
            // Keep the timer and navigation controls fixed.
            SDeckPromptdTopBar(
              type:
                  revealVotes
                      ? SDeckPromptdTopBarType.default_
                      : SDeckPromptdTopBarType.timer,
              showRoundDetails: !revealVotes || voteCounts.isNotEmpty,
              round: 'Results',
              opposingPlayer: 'Round ${scenario.roundNumber}',
              timerValue: remainingSeconds.toString(),
              onPausePressed: onPause,
              onRightIconPressed: onMore,
            ),

            // The prompt and all voting rows now scroll together.
            Expanded(
              child: ListView(
                key: PageStorageKey<String>('promptd-voting-${scenario.id}'),
                padding: EdgeInsets.zero,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(
                      SDeckSpace.margin16,
                      0,
                      SDeckSpace.margin16,
                      SDeckSpace.gap16,
                    ),
                    child: SDeckSpeechBubble(
                      text: scenario.prompt,
                      compact: true,
                    ),
                  ),

                  for (var i = 0; i < scenario.submissions.length; i++)
                    _row(scenario.submissions[i], i),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  // The shared row has no tap of its own.
  // Preserve the existing voting interaction.
  Widget _row(PromptdSubmission submission, int index) {
    final selected = selectedSubmissionId == submission.id;

    final isYou =
        currentPlayerId != null && submission.playerId == currentPlayerId;

    final count = voteCounts[submission.id] ?? 0;
    final List<Widget> avatars = _avatars(submission, count, isYou, selected);

    return GestureDetector(
      key: ValueKey(submission.id),
      onTap:
          votingLocked ||
                  revealVotes ||
                  scenario.submissions.any((s) => s.playerId == currentPlayerId)
              ? null
              : () => onVoteSelected?.call(submission.id),
      child: SDeckVoteTarget(
        // Preserve the existing Figma row heights.
        height: scenario.submissions.length >= 3 ? 205.33 : 308,
        label: '#${submission.rank}',
        color:
            index.isEven
                ? SDeckVoteTargetColor.tangerine
                : SDeckVoteTargetColor.mintGreen,
        cardPosition:
            index.isEven
                ? SDeckVoteTargetCardPosition.left
                : SDeckVoteTargetCardPosition.right,
        selected: selected || isYou,
        showInfo: !revealVotes || count > 0,
        caption:
            revealVotes
                ? null
                : isYou
                ? 'You'
                : selected
                ? 'Selected'
                : null,
        imagePath: submission.imagePath,
        voterAvatars: avatars,
        voters:
            avatars.isNotEmpty
                ? const []
                : revealVotes
                ? List.filled(count, const SDeckVoteTargetVoter())
                : selected || isYou
                ? const [SDeckVoteTargetVoter()]
                : const [],
      ),
    );
  }

  List<Widget> _avatars(
    PromptdSubmission submission,
    int count,
    bool isYou,
    bool selected,
  ) {
    final Widget Function(String uid)? build = profileFor;
    if (build == null) return const [];
    if (revealVotes) {
      final List<String> ids = voterIds[submission.id] ?? const <String>[];
      return [for (final String id in ids.take(count)) build(id)];
    }
    if ((selected || isYou) && currentPlayerId != null) {
      return [build(currentPlayerId!)];
    }
    return const [];
  }
}
