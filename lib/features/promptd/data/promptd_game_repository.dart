/*---------------------- promptd_game_repository.dart -----------------------*/
// Firestore writes for this phone's Prompt'd pick. The document is the
// current-round match that lists this uid. Only picks.{uid} changes.
// Server rules are still the authority.
//
// Usage:
//   PromptdGameRepository(uid: uid).writePick(gameId, 'card-4')
//   PromptdGameRepository(uid: uid).writePick(gameId, null)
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

  // Prompt'd Dev keeps the in-memory fixture, so this is a no-op there.
  Future<void> writePick(String gameId, String? imagePath) async {
    if (!LocalGameplay.enabled) return;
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

  // Asks the server to flip phase from picking to voting when every slot
  // is filled or pickEndsAt has passed. Server rules stay the authority.
  Future<void> closePickIfReady(String gameId) async {
    if (!LocalGameplay.enabled) return;
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;
    final token = await user.getIdToken();
    final client = http.Client();
    try {
      await client
          .post(
            LocalGameplay.endpoint('closePromptdPick'),
            headers: {
              'Content-Type': 'application/json',
              'Authorization': 'Bearer $token',
            },
            body: jsonEncode({
              'data': {'gameId': gameId},
            }),
          )
          .timeout(const Duration(seconds: 15));
    } finally {
      client.close();
    }
  }
}
