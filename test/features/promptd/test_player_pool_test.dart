import 'package:flutter_test/flutter_test.dart';
import 'package:socialdeck/dev_tools/test_player_pool.dart';

void main() {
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
