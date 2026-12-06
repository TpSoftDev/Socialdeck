import 'dart:async';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:socialdeck/features/promptd/data/game_preparation_repository.dart';

class ReservedTestPlayer {
  const ReservedTestPlayer(this.uid, this.name);
  final String uid, name;
}

// Restored Firebase authentication can outlive the shared account reservation.
// Never renew/reclaim an expired lease or sign out personal users here.
Future<void> restoreSharedTestLogin({
  required String? uid,
  required Future<void> Function() resume,
  required Future<void> Function() signOut,
}) async {
  if (uid == null || !RegExp(r'^promptd-shared-(0[1-9]|1[0-9]|20)$').hasMatch(uid)) return;
  try {
    await resume();
  } on GamePreparationException catch (error) {
    if (!{'PERMISSION_DENIED', 'UNAUTHENTICATED', 'FAILED_PRECONDITION'}.contains(error.code)) rethrow;
    await signOut();
  }
}

List<ReservedTestPlayer> parseReservedPlayers(dynamic value) {
  if (value is! List || value.length < 4 || value.length > 8) {
    throw const FormatException('Expected 4 to 8 reserved players.');
  }
  final players =
      value.map((entry) {
        if (entry is! Map ||
            entry['uid'] is! String ||
            !RegExp(
              r'^promptd-shared-(0[1-9]|1[0-9]|20)$',
            ).hasMatch(entry['uid'] as String) ||
            entry['username'] is! String ||
            (entry['username'] as String).isEmpty) {
          throw const FormatException('Invalid reserved player.');
        }
        return ReservedTestPlayer(
          entry['uid'] as String,
          entry['username'] as String,
        );
      }).toList();
  if (players.map((p) => p.uid).toSet().length != players.length) {
    throw const FormatException('Duplicate reserved player.');
  }
  return players;
}

/// No credentials are bundled or written to disk. Firebase manages sign-in.
class TestPlayerPoolClient {
  final _api = GamePreparationRepository();
  Timer? _heartbeat;
  bool _renewing = false;
  Future<Map<String, dynamic>> call(
    String action, [
    Map<String, dynamic> extra = const {},
  ]) => _api.call(
    'managePromptdSharedPlayers',
    '',
    data: {'action': action, ...extra},
  );

  Future<List<ReservedTestPlayer>> load(
    int count, {
    required bool reserve,
  }) async {
    final result = await call(
      reserve ? 'reserve' : 'resume',
      reserve ? {'count': count} : {},
    );
    return parseReservedPlayers(result['players']);
  }

  void keepAlive({
    required bool Function() busy,
    required void Function() onError,
  }) {
    _heartbeat ??= Timer.periodic(const Duration(minutes: 1), (_) async {
      if (_renewing || busy()) return;
      _renewing = true;
      try {
        await call('renew');
      } catch (_) {
        onError();
      } finally {
        _renewing = false;
      }
    });
  }

  Future<void> signIn(FirebaseAuth auth, String uid) async {
    final result = await call('credentials', {'uid': uid});
    await Future<void>.delayed(
      Duration(milliseconds: (result['signInDelayMs'] as num).toInt()),
    );
    await auth.signInWithEmailAndPassword(
      email: result['email'] as String,
      password: result['password'] as String,
    );
  }

  Future<void> release() async {
    await call('release');
    _heartbeat?.cancel();
    _heartbeat = null;
  }
}
