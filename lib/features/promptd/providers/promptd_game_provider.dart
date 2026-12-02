import '../domain/promptd_standing.dart';
/*----------------------- promptd_game_provider.dart ------------------------*/
// The signed-in player's view of the current Prompt'd game. Pages watch
// this instead of holding the round in the lobby. Local gameplay reads
// the game document and the matches. Each match snapshot includes the
// ballots already stored, so a saved choice comes back with the match.
// Prompt'd Dev keeps the in-memory fixture when that flag is off.
//
// Usage:
//   ref.watch(promptdGameProvider(gameId))
//   game.ballots['r1m1']?[uid]
/*--------------------------------------------------------------------------*/

//-------------------------------- Imports --------------------------------//
import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:socialdeck/features/promptd/domain/promptd_match_fixture.dart';
import 'package:socialdeck/features/promptd/domain/promptd_room_fixture.dart';
import 'package:socialdeck/features/promptd/domain/promptd_vote_models.dart';
import 'package:socialdeck/shared/providers/auth_state_provider.dart';

//----------------------------- PromptdGameState ----------------------------//
class PromptdGameState {
  const PromptdGameState({
    required this.gameId,
    required this.partyId,
    required this.currentRound,
    required this.roundAmount,
    required this.phase,
    this.actionSeconds,
    this.voteRevealSeconds = 15,
    this.pickEndsAt,
    this.pickOpensAt,
    this.startedAt,
    this.voteEndsAt,
    this.voteOpensAt,
    this.standings = const [],
    this.standingsStartedAt,
    this.standingsEndsAt,
    this.resultsStartedAt,
    this.resultsEndsAt,
    this.currentVoteMatchId,
    required this.mine,
    required this.payload,
    this.tutorialEnabled = false,
    this.tutorialStartedAt,
    this.tutorialEndsAt,
    this.tutorialSkipVotes = const {},
    this.ballots = const {},
    this.displays = const {},
  });

  final String gameId;
  final String partyId;
  final int currentRound;
  final int roundAmount;

  // picking until every slot is filled or pickEndsAt arrives, then voting
  final String phase;
  final int? actionSeconds;
  final int voteRevealSeconds;
  final DateTime? pickEndsAt;
  final DateTime? pickOpensAt;
  final DateTime? startedAt;

  // Server clock for the match that is open. Null until voting starts.
  final DateTime? voteEndsAt;
  final DateTime? voteOpensAt;
  final List<PromptdStanding> standings;
  final DateTime? standingsStartedAt;
  final DateTime? standingsEndsAt;
  final DateTime? resultsStartedAt;
  final DateTime? resultsEndsAt;
  final String? currentVoteMatchId;
  final PromptdPlacedMatch mine;

  final bool tutorialEnabled;
  final DateTime? tutorialStartedAt;
  final DateTime? tutorialEndsAt;
  final Map<String, bool> tutorialSkipVotes;

  // Current-round matches, in document order. Reveal reads this list.
  final List<PromptdPlacedMatch> payload;

  // Empty or partially prepared match snapshots must never unlock picking.
  bool get currentRoundPromptsReady => payload.isNotEmpty &&
      payload.every((match) => match.promptId.trim().isNotEmpty);


  // matchId -> voter uid -> chosen player id. Filled from the match
  // document the listener already watches, so the page does not poll.
  final Map<String, Map<String, String>> ballots;

  // matchId -> server result. The phone does not pick the winner.
  final Map<String, PromptdMatchDisplay> displays;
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
      QuerySnapshot<Map<String, dynamic>>? latestVotes;
      var votesSettled = false;

      void emit() {
        final gameSnap = latestGame;
        if (gameSnap == null) return;
        if (!gameSnap.exists) {
          controller.add(null);
          return;
        }
        final matchSnap = latestMatches;
        if (matchSnap == null || !votesSettled) return;
        controller.add(_fromDocs(gameId, uid, gameSnap, matchSnap, latestVotes));
      }

      final gameSub = gameRef.snapshots().listen((snap) {
        latestGame = snap;
        emit();
      }, onError: controller.addError);

      final matchesSub = matchesRef.snapshots().listen((snap) {
        latestMatches = snap;
        emit();
      }, onError: controller.addError);

      // A denied read must not hide the match. The result rows stay empty.
      final votesSub = gameRef.collection('finalizedVotes').snapshots().listen((
        snap,
      ) {
        latestVotes = snap;
        votesSettled = true;
        emit();
      }, onError: (_) {
        votesSettled = true;
        emit();
      });

      controller.onCancel = () async {
        await gameSub.cancel();
        await matchesSub.cancel();
        await votesSub.cancel();
      };

      return controller.stream;
    });

// Only this round's matches. Names stay as uids until the lobby supplies them.
PromptdGameState? _fromDocs(
  String gameId,
  String uid,
  DocumentSnapshot<Map<String, dynamic>> gameSnap,
  QuerySnapshot<Map<String, dynamic>> matchSnap,
  QuerySnapshot<Map<String, dynamic>>? votesSnap,
) {
  final data = gameSnap.data();
  if (data == null) return null;
  final round = data['currentRound'] as int;
  final current = <PromptdPlacedMatch>[];
  final ballots = <String, Map<String, String>>{};
  PromptdPlacedMatch? mine;
  for (final doc in matchSnap.docs) {
    if (doc.data()['round'] != round) continue;
    final match = _placedMatch(doc);
    current.add(match);
    ballots[doc.id] = _ballotMap(doc.data()['votes']);
    if (match.slots.any((slot) => slot.playerId == uid)) mine = match;
  }
  if (mine == null) return null;
  final pickEndsAt = data['pickEndsAt'];
  final voteEndsAt = data['voteEndsAt'];
  final startedAt = data['tutorialStartedAt'];
  final endsAt = data['tutorialEndsAt'];
  final rawVotes = data['tutorialSkipVotes'];
  return PromptdGameState(
    gameId: gameId,
    partyId: data['partyId'] as String,
    currentRound: round,
    roundAmount: data['roundAmount'] as int,
    phase: data['phase'] as String,
    actionSeconds: data['actionSeconds'] as int?,
    voteRevealSeconds: data['voteRevealSeconds'] as int? ?? 15,
    pickEndsAt: pickEndsAt is Timestamp ? pickEndsAt.toDate() : null,
    pickOpensAt: data['pickOpensAt'] is Timestamp ? (data['pickOpensAt'] as Timestamp).toDate() : null,
    startedAt: data['startedAt'] is Timestamp
        ? (data['startedAt'] as Timestamp).toDate()
        : null,
    voteEndsAt: voteEndsAt is Timestamp ? voteEndsAt.toDate() : null,
    voteOpensAt: data['voteOpensAt'] is Timestamp ? (data['voteOpensAt'] as Timestamp).toDate() : null,
    currentVoteMatchId: data['currentVoteMatchId'] as String?,
    resultsStartedAt: data['resultsStartedAt'] is Timestamp ? (data['resultsStartedAt'] as Timestamp).toDate() : null,
    resultsEndsAt: data['resultsEndsAt'] is Timestamp ? (data['resultsEndsAt'] as Timestamp).toDate() : null,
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
    ballots: ballots,
    displays: _displays(votesSnap, round),
    standingsStartedAt: (data['standingsStartedAt'] as Timestamp?)?.toDate(),
    standingsEndsAt: (data['standingsEndsAt'] as Timestamp?)?.toDate(),
    standings: [for(final p in (data['standings'] as List? ?? []))
      PromptdStanding(playerId:p['playerId'] as String, playerName:p['playerName'] as String,
        points:(p['points'] as num).toInt(), rank:(p['rank'] as num).toInt())],
  );
}

Map<String, PromptdMatchDisplay> _displays(
  QuerySnapshot<Map<String, dynamic>>? votesSnap,
  int round,
) {
  if (votesSnap == null) return const {};
  for (final doc in votesSnap.docs) {
    if (doc.id != '$round') continue;
    final raw = doc.data()['display'];
    if (raw is! Map) return const {};
    return {
      for (final entry in raw.entries)
        if (_display(entry.key.toString(), entry.value) != null)
          entry.key.toString(): _display(entry.key.toString(), entry.value)!,
    };
  }
  return const {};
}

PromptdMatchDisplay? _display(String matchId, Object? raw) {
  if (raw is! Map) return null;
  final players = raw['players'];
  final winners = raw['winnerIds'];
  final missing = raw['missingVoters'];
  return PromptdMatchDisplay(
    scoreChanges: raw['awards'] is Map ? {for (final e in (raw['awards'] as Map).entries) if(e.value is Map && e.value['delta'] is int) e.key.toString(): e.value['delta'] as int} : const {},
    ballots: _ballotMap(raw['ballots']),
    matchId: raw['matchId'] as String? ?? matchId,
    outcome: raw['outcome'] as String? ?? 'winner',
    winnerIds: winners is List
        ? [for (final id in winners) id.toString()]
        : const [],
    players: players is List
        ? [
            for (final player in players)
              if (player is Map)
                PromptdDisplayPlayer(
                  playerId: player['playerId']?.toString() ?? '',
                  votes: player['votes'] is int ? player['votes'] as int : 0,
                ),
          ]
        : const [],
    missingVoters: missing is List
        ? [for (final id in missing) id.toString()]
        : const [],
  );
}

// votes.{uid} is the chosen player. Empty and non-string values are
// not a ballot yet.
Map<String, String> _ballotMap(Object? raw) {
  if (raw is! Map) return const {};
  return {
    for (final entry in raw.entries)
      if (entry.value is String && (entry.value as String).isNotEmpty)
        entry.key.toString(): entry.value as String,
  };
}

PromptdPlacedMatch _placedMatch(
  QueryDocumentSnapshot<Map<String, dynamic>> doc,
) {
  final data = doc.data();
  final players = List<String>.from(data['players'] as List);
  final picks = Map<String, dynamic>.from(data['picks'] as Map);
  return PromptdPlacedMatch(
    matchId: doc.id,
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
