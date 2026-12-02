/*------------------------- promptd_vote_models.dart ------------------------*/
// Domain models and phase enums for Prompt'd reveal, voting, and results.
// Shared between the reveal stage, voting stack, and round flow page so
// pairs (2 submissions) and throuples (3 submissions) use the same contract.
//
// Usage:
//   PromptdScenario(id: 'm1', prompt: '...', submissions: [...], roundNumber: 1)
/*--------------------------------------------------------------------------*/

//-------------------------------- Imports --------------------------------//
import 'package:flutter/material.dart';

//--------------------------------- Enums ---------------------------------//
enum PromptdOutcome {
  winner,
  loser,
  tie,
  kill,
  doubleKill,
}

enum PromptdScreenPhase {
  votingIntroduction,
  scenarioReveal,
  voting,
  revealingVotes,
  results,
}

// Reveal order for a match. Throuples play thirdCard after a transition beat.
enum PromptdRevealStage {
  blank,
  prompt,
  minimized,
  firstCard,
  transition,
  secondCard,
  thirdCard,
  finished,
}

//--------------------------- PromptdSubmission ---------------------------//
@immutable
class PromptdSubmission {
  const PromptdSubmission({
    required this.id,
    required this.rank,
    required this.color,
    this.imagePath,
    this.playerId,
    this.playerName,
  });

  final String id;
  final int rank;
  final Color color;
  final String? imagePath;
  final String? playerId;
  final String? playerName;
}

//---------------------------- PromptdScenario ----------------------------//
@immutable
class PromptdScenario {
  const PromptdScenario({
    required this.id,
    required this.prompt,
    required this.submissions,
    required this.roundNumber,
  });

  final String id;
  final String prompt;
  final List<PromptdSubmission> submissions;
  final int roundNumber;
}

//-------------------------- PromptdMatchDisplay --------------------------//
/// The result document for one match. The phone does not choose the winner.
class PromptdMatchDisplay {
  const PromptdMatchDisplay({
    required this.matchId,
    required this.outcome,
    required this.winnerIds,
    required this.players,
    required this.missingVoters,
    this.scoreChanges = const {},
    this.ballots = const {},
  });

  final String matchId;

  /// winner, tie, kill, or doubleKill.
  final String outcome;
  final List<String> winnerIds;
  final List<PromptdDisplayPlayer> players;
  final List<String> missingVoters;
  final Map<String, int> scoreChanges;
  final Map<String, String> ballots;
}

class PromptdDisplayPlayer {
  const PromptdDisplayPlayer({required this.playerId, required this.votes});

  final String playerId;
  final int votes;
}

//--------------------------- PromptdVoteResult ---------------------------//
@immutable
class PromptdVoteResult {
  const PromptdVoteResult({
    required this.submissionId,
    required this.voterIds,
    this.points = 0,
    this.outcome,
  });

  final String submissionId;
  final List<String> voterIds;
  final int points;
  final PromptdOutcome? outcome;

  int get voteCount => voterIds.length;
}

//-------------------------- PromptdRoundResults --------------------------//
@immutable
class PromptdRoundResults {
  const PromptdRoundResults({
    required this.entries,
    required this.playerScoreChange,
    this.winningSubmissionIds = const [],
  });

  final List<PromptdVoteResult> entries;
  final List<String> winningSubmissionIds;
  final int playerScoreChange;

  PromptdVoteResult? forSubmission(String id) {
    for (final entry in entries) {
      if (entry.submissionId == id) {
        return entry;
      }
    }
    return null;
  }
}
