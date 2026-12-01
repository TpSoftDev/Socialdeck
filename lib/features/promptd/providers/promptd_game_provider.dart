/*----------------------- promptd_game_provider.dart ------------------------*/
// The signed-in player's view of the current Prompt'd game. Pages watch
// this instead of holding the round in the lobby. Local gameplay reads
// the game document and the matches. Prompt'd Dev keeps the in-memory
// fixture when that flag is off.
//
// Usage:
//   ref.watch(promptdGameProvider(gameId))
/*--------------------------------------------------------------------------*/

//-------------------------------- Imports --------------------------------//
import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:socialdeck/features/promptd/domain/promptd_match_fixture.dart';
import 'package:socialdeck/features/promptd/domain/promptd_room_fixture.dart';
import 'package:socialdeck/shared/providers/auth_state_provider.dart';

//----------------------------- PromptdGameState ----------------------------//
class PromptdGameState {
  const PromptdGameState({
    required this.gameId,
    required this.partyId,
    required this.currentRound,
    required this.roundAmount,
    required this.phase,
    required this.pickEndsAt,
    required this.mine,
    required this.payload,
    this.tutorialEnabled = false,
    this.tutorialStartedAt,
    this.tutorialEndsAt,
    this.tutorialSkipVotes = const {},
  });

  final String gameId;
  final String partyId;
  final int currentRound;
  final int roundAmount;

  // picking until every slot is filled or pickEndsAt arrives, then voting
  final String phase;
  final DateTime pickEndsAt;
  final PromptdPlacedMatch mine;

  final bool tutorialEnabled;
  final DateTime? tutorialStartedAt;
  final DateTime? tutorialEndsAt;
  final Map<String, bool> tutorialSkipVotes;

  // Current-round matches, in document order. Reveal reads this list.
  final List<PromptdPlacedMatch> payload;
}

//--------------------------- promptdGameProvider ---------------------------//
// Null when signed out or this uid is not in a match this round.
final promptdGameProvider = StreamProvider.autoDispose
    .family<PromptdGameState?, String>((ref, gameId) {
      final uid = ref.watch(currentUserProvider)?.uid;
      if (uid == null) return Stream<PromptdGameState?>.value(null);

      final gameRef = FirebaseFirestore.instance.doc('promptdGames/$gameId');
      final matchesRef = gameRef.collection('matches');

      final controller = StreamController<PromptdGameState?>();
      DocumentSnapshot<Map<String, dynamic>>? latestGame;
      QuerySnapshot<Map<String, dynamic>>? latestMatches;

      void emit() {
        final gameSnap = latestGame;
        if (gameSnap == null) return;
        if (!gameSnap.exists) {
          controller.add(null);
          return;
        }
        final matchSnap = latestMatches;
        if (matchSnap == null) return;
        controller.add(_fromDocs(gameId, uid, gameSnap, matchSnap));
      }

      final gameSub = gameRef.snapshots().listen((snap) {
        latestGame = snap;
        emit();
      }, onError: controller.addError);

      final matchesSub = matchesRef.snapshots().listen((snap) {
        latestMatches = snap;
        emit();
      }, onError: controller.addError);

      controller.onCancel = () async {
        await gameSub.cancel();
        await matchesSub.cancel();
      };

      return controller.stream;
    });

// Only this round's matches. Names stay as uids until the lobby supplies them.
PromptdGameState? _fromDocs(
  String gameId,
  String uid,
  DocumentSnapshot<Map<String, dynamic>> gameSnap,
  QuerySnapshot<Map<String, dynamic>> matchSnap,
) {
  final data = gameSnap.data();
  if (data == null) return null;
  final round = data['currentRound'] as int;
  final current = <PromptdPlacedMatch>[];
  PromptdPlacedMatch? mine;
  for (final doc in matchSnap.docs) {
    if (doc.data()['round'] != round) continue;
    final match = _placedMatch(doc);
    current.add(match);
    if (match.slots.any((slot) => slot.playerId == uid)) mine = match;
  }
  if (mine == null) return null;
  final pickEndsAt = data['pickEndsAt'];
  final startedAt = data['tutorialStartedAt'];
  final endsAt = data['tutorialEndsAt'];
  final rawVotes = data['tutorialSkipVotes'];
  return PromptdGameState(
    gameId: gameId,
    partyId: data['partyId'] as String,
    currentRound: round,
    roundAmount: data['roundAmount'] as int,
    phase: data['phase'] as String,
    pickEndsAt: pickEndsAt is Timestamp
        ? pickEndsAt.toDate()
        : DateTime.fromMillisecondsSinceEpoch(0),
    tutorialEnabled: data['tutorialEnabled'] == true,
    tutorialStartedAt: startedAt is Timestamp ? startedAt.toDate() : null,
    tutorialEndsAt: endsAt is Timestamp ? endsAt.toDate() : null,
    tutorialSkipVotes: rawVotes is Map
        ? {
            for (final entry in rawVotes.entries)
              if (entry.value == true) entry.key.toString(): true,
          }
        : const {},
    mine: mine,
    payload: current,
  );
}

PromptdPlacedMatch _placedMatch(
  QueryDocumentSnapshot<Map<String, dynamic>> doc,
) {
  final data = doc.data();
  final players = List<String>.from(data['players'] as List);
  final picks = Map<String, dynamic>.from(data['picks'] as Map);
  return PromptdPlacedMatch(
    promptId: data['promptId'] as String? ?? '',
    slots: [
      for (final id in players)
        PromptdMatchSlot(
          playerId: id,
          playerName: id,
          imagePath: _placedPath(picks[id]),
        ),
    ],
  );
}

// The match stores an empty string for a missing card. The screen treats
// that as no image.
String? _placedPath(Object? value) {
  if (value is! String || value.isEmpty) return null;
  return value;
}
