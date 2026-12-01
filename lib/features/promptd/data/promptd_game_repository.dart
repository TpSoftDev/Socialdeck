/*---------------------- promptd_game_repository.dart -----------------------*/
// Firestore writes for this phone's Prompt'd pick. The document is the
// current-round match that lists this uid. Only picks.{uid} changes.
// Server rules are still the authority.
//
// Usage:
//   PromptdGameRepository(uid: uid).writePick(gameId, 'card-4')
//   PromptdGameRepository(uid: uid).writePick(gameId, null)
//   PromptdGameRepository(uid: uid).castVote(
//     gameId: gameId,
//     round: 1,
//     matchId: 'r1m1',
//     voterPlayerId: uid,
//     submissionPlayerId: 'other-uid',
//   )
/*--------------------------------------------------------------------------*/

//-------------------------------- Imports --------------------------------//
import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:http/http.dart' as http;
import 'package:socialdeck/config/local_gameplay.dart';

//--------------------------- PromptdGameRepository --------------------------//
class PromptdGameRepository {
  PromptdGameRepository({
    required this.uid,
    FirebaseFirestore? firestore,
  }) : _db = firestore ?? FirebaseFirestore.instance;

  final String uid;
  final FirebaseFirestore _db;

  Future<void> writePick(String gameId, String? imagePath) async {
    final gameRef = _db.doc('promptdGames/$gameId');
    final game = await gameRef.get();
    final data = game.data();
    if (data == null) {
      throw StateError('Game not found.');
    }
    final round = data['currentRound'] as int;
    final matches = await gameRef.collection('matches').get();
    QueryDocumentSnapshot<Map<String, dynamic>>? mine;
    for (final doc in matches.docs) {
      if (doc.data()['round'] != round) continue;
      final players = List<String>.from(doc.data()['players'] as List);
      if (players.contains(uid)) {
        mine = doc;
        break;
      }
    }
    if (mine == null) {
      throw StateError('This player is not in a match this round.');
    }
    // Empty string is put-back. The update key is only this uid, which
    // is what the rules allow.
    await mine.reference.update(<String, dynamic>{
      'picks.$uid': imagePath ?? '',
    });
    if (imagePath != null && imagePath.isNotEmpty) {
      await closePickIfReady(gameId);
    }
  }

  Future<void> voteSkipTutorial(String gameId) async {
    await _db.doc('promptdGames/$gameId').update({
      'tutorialSkipVotes.$uid': true,
    });
    await _call('closePromptdTutorial', gameId);
  }

  Future<void> closeTutorialIfReady(String gameId) =>
      _call('closePromptdTutorial', gameId);

  // Asks the server to flip phase from picking to voting when every slot
  // is filled or pickEndsAt has passed. Server rules stay the authority.
  // Starts the shared 20s when the card hand is on screen.
  Future<void> openPick(String gameId) => _call('openPromptdPick', gameId);

  Future<void> closePickIfReady(String gameId) =>
      _call('closePromptdPick', gameId);

  // Locks the open match when every eligible voter has a ballot, or the
  // server clock has passed. A missing ballot still locks.
  Future<void> closeVoteIfReady(String gameId) =>
      _call('closePromptdVote', gameId);

  // Rules reject a client write of votes. The callable stores one ballot,
  // votes.{voter}, after the signed-in uid matches voterPlayerId.
  Future<void> castVote({
    required String gameId,
    required int round,
    required String matchId,
    required String voterPlayerId,
    required String submissionPlayerId,
  }) => _call('castPromptdVote', gameId, {
    'round': round,
    'matchId': matchId,
    'voterPlayerId': voterPlayerId,
    'submissionPlayerId': submissionPlayerId,
  }).then((_) => closeVoteIfReady(gameId));

  Future<void> _call(
    String function,
    String gameId, [
    Map<String, dynamic>? fields,
  ]) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;
    final projectId = FirebaseAuth.instance.app.options.projectId;
    final token = await user.getIdToken();
    final client = http.Client();
    try {
      await client
          .post(
            LocalGameplay.resolveEndpoint(projectId, function),
            headers: {
              'Content-Type': 'application/json',
              'Authorization': 'Bearer $token',
            },
            body: jsonEncode({
              'data': {'gameId': gameId, ...?fields},
            }),
          )
          .timeout(const Duration(seconds: 15));
    } finally {
      client.close();
    }
  }
}
