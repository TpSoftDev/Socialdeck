/*------------------- promptd_game_actions_provider.dart -------------------*/
// Commands for this phone's pick. Pages call this. They do not write
// Firestore. The watch provider stays a snapshot.
//
// Usage:
//   ref.read(promptdGameActionsProvider).writePick(gameId, 'card-4')
//   ref.read(promptdGameActionsProvider).writePick(gameId, null)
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

  Future<void> closePickIfReady(String gameId) {
    final repository = _repository;
    if (repository == null) return Future<void>.value();
    return repository.closePickIfReady(gameId);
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
