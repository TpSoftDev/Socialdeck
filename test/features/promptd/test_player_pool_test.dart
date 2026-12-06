import 'package:flutter_test/flutter_test.dart';
import 'package:socialdeck/dev_tools/test_player_pool.dart';
import 'package:socialdeck/features/promptd/data/game_preparation_repository.dart';

void main() {
  test('restart restores a valid shared session without signing out', () async {
    var resumed = false, signedOut = false;
    await restoreSharedTestLogin(uid: 'promptd-shared-12',
      resume: () async { resumed = true; }, signOut: () async { signedOut = true; });
    expect(resumed, true);
    expect(signedOut, false);
  });
  test('expired shared session returns to sign-in instead of broken home', () async {
    for (final code in ['PERMISSION_DENIED', 'UNAUTHENTICATED', 'FAILED_PRECONDITION']) {
      var signedOut = false;
      await restoreSharedTestLogin(uid: 'promptd-shared-12',
        resume: () async { throw GamePreparationException(code, 'Session ended'); },
        signOut: () async { signedOut = true; });
      expect(signedOut, true);
    }
  });
  test('network failures preserve login and personal accounts are untouched', () async {
    var signedOut = false, resumed = false;
    await expectLater(restoreSharedTestLogin(uid: 'promptd-shared-12',
      resume: () async { throw GamePreparationException('UNAVAILABLE', 'Offline'); },
      signOut: () async { signedOut = true; }), throwsA(isA<GamePreparationException>()));
    expect(signedOut, false);
    for (final uid in [null, 'personal-user']) {
      await restoreSharedTestLogin(uid: uid, resume: () async { resumed = true; },
        signOut: () async { signedOut = true; });
    }
    expect(resumed, false);
    expect(signedOut, false);
  });
  List<Map<String, String>> roster(int count) => List.generate(
    count,
    (i) => {
      'uid': 'promptd-shared-${(i + 1).toString().padLeft(2, '0')}',
      'username': 'Player ${i + 1}',
    },
  );
  test('accepts all supported roster sizes without passwords', () {
    for (var count = 4; count <= 8; count++) {
      final players = parseReservedPlayers(roster(count));
      expect(players.length, count);
      expect(players.first.name, 'Player 1');
    }
  });
  test('rejects invalid sizes, duplicate or personal identities', () {
    for (final count in [0, 3, 9, 16]) {
      expect(() => parseReservedPlayers(roster(count)), throwsFormatException);
    }
    final duplicate = roster(4)
      ..[1] = {'uid': 'promptd-shared-01', 'username': 'Copy'};
    expect(() => parseReservedPlayers(duplicate), throwsFormatException);
    final personal = roster(4)
      ..[1] = {'uid': 'personal-uid', 'username': 'Personal'};
    expect(() => parseReservedPlayers(personal), throwsFormatException);
  });
}
