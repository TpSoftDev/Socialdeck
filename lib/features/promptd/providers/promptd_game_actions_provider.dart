/*------------------- promptd_game_actions_provider.dart -------------------*/
// Commands for this phone's pick. Pages call this. They do not write
// Firestore. The watch provider stays a snapshot.
//
// Usage:
//   ref.read(promptdGameActionsProvider).writePick(gameId, 'card-4')
//   ref.read(promptdGameActionsProvider).writePick(gameId, null)
//   ref.read(promptdGameActionsProvider).castVote(
//     gameId: gameId,
//     round: 1,
//     matchId: 'r1m1',
//     submissionPlayerId: 'other-uid',
//   )
/*--------------------------------------------------------------------------*/

//-------------------------------- Imports --------------------------------//
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:socialdeck/features/promptd/data/promptd_game_repository.dart';
import 'package:socialdeck/shared/providers/auth_state_provider.dart';

//--------------------------- PromptdGameActions ----------------------------//
class PromptdGameActions {
  PromptdGameActions(this._repository);

  final PromptdGameRepository? _repository;

  Future<void> writePick(String gameId, String? imagePath) {
    final repository = _repository;
    if (repository == null) {
      throw StateError('Sign in to place a card.');
    }
    return repository.writePick(gameId, imagePath);
  }

  Future<void> openPick(String gameId) {
    final repository = _repository;
    if (repository == null) return Future<void>.value();
    return repository.openPick(gameId);
  }

  Future<void> closePickIfReady(String gameId) {
    final repository = _repository;
    if (repository == null) return Future<void>.value();
    return repository.closePickIfReady(gameId);
  }

  Future<void> closeVoteIfReady(String gameId) {
    final repository = _repository;
    if (repository == null) return Future<void>.value();
    return repository.closeVoteIfReady(gameId);
  }

  // This phone's choice for one match. The server writes votes.{uid}.
  // The phone does not write the finalized pair document.
  Future<void> castVote({
    required String gameId,
    required int round,
    required String matchId,
    required String submissionPlayerId,
  }) {
    final repository = _repository;
    if (repository == null) {
      throw StateError('Sign in to vote.');
    }
    return repository.castVote(
      gameId: gameId,
      round: round,
      matchId: matchId,
      voterPlayerId: repository.uid,
      submissionPlayerId: submissionPlayerId,
    );
  }

  Future<void> voteSkipTutorial(String gameId) {
    final repository = _repository;
    if (repository == null) {
      throw StateError('Sign in to skip the tutorial.');
    }
    return repository.voteSkipTutorial(gameId);
  }

  Future<void> closeTutorialIfReady(String gameId) {
    final repository = _repository;
    if (repository == null) return Future<void>.value();
    return repository.closeTutorialIfReady(gameId);
  }
}

//------------------------ promptdGameActionsProvider -----------------------//
final promptdGameActionsProvider = Provider.autoDispose<PromptdGameActions>((
  ref,
) {
  final uid = ref.watch(currentUserProvider)?.uid;
  return PromptdGameActions(
    uid == null ? null : PromptdGameRepository(uid: uid),
  );
});
