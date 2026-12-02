import 'package:flutter_test/flutter_test.dart';
import 'package:socialdeck/shared/server_game_clock.dart';

void main() {
  for (final skew in [-300, 300]) {
    test('corrects a phone clock skewed by $skew seconds', () {
      var tick = Duration.zero;
      var wall = DateTime.utc(2026).add(Duration(seconds: skew));
      final clock = ServerGameClock(wallNow: () => wall, elapsed: () => tick);
      final server = DateTime.utc(2026);
      tick = const Duration(milliseconds: 200);
      expect(clock.applySample(serverTime: server, sent: Duration.zero, received: tick), true);
      expect(clock.now(), server.add(const Duration(milliseconds: 100)));
      // Switching between players reads the same clock and deadline.
      final end = server.add(const Duration(seconds: 15));
      final hostRemaining = end.difference(clock.now());
      tick += const Duration(seconds: 4);
      final player2Remaining = end.difference(clock.now());
      expect(player2Remaining, hostRemaining - const Duration(seconds: 4));
      wall = wall.add(const Duration(days: 1));
      expect(end.difference(clock.now()), player2Remaining);
      tick += const Duration(seconds: 2);
      expect(end.difference(clock.now()), hostRemaining - const Duration(seconds: 6));
    });
  }
  test('rejects slow samples without losing the last correction', () {
    var tick = Duration.zero;
    final clock = ServerGameClock(elapsed: () => tick);
    final server = DateTime.utc(2026);
    expect(clock.applySample(serverTime: server, sent: tick, received: tick), true);
    tick = const Duration(seconds: 8);
    expect(clock.applySample(serverTime: server, sent: Duration.zero, received: tick), false);
    expect(clock.now(), server.add(tick));
    expect(clock.synchronized, true);
  });
}
