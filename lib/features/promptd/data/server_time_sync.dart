import 'package:socialdeck/shared/server_game_clock.dart';
import 'game_preparation_repository.dart';

/// Deduplicated across account switches; use the quickest of three samples
/// to reduce network/cold-start delay. Failure preserves the last good sample.
class ServerTimeSync {
  static Future<void>? _pending;
  static Duration? _lastSync;
  static Duration? _lastAttempt;
  static Future<void> refresh() {
    final clock = ServerGameClock.instance;
    if (_pending != null) return _pending!;
    if (_lastSync != null && clock.tick - _lastSync! < const Duration(minutes: 1)) {
      return Future.value();
    }
    if (_lastAttempt != null && clock.tick - _lastAttempt! < const Duration(seconds: 10)) return Future.value();
    _lastAttempt = clock.tick;
    return _pending = _sample().whenComplete(() => _pending = null);
  }
  static Future<void> _sample() async {
    final clock = ServerGameClock.instance;
    final repository = GamePreparationRepository();
    Duration? best;
    try {
      for (var i = 0; i < 3; i++) {
        final sent = clock.tick;
        final result = await repository.call('getPromptdServerTime', '');
        final received = clock.tick;
        final ms = result['serverTimeMs'];
        final rtt = received - sent;
        if (ms is! num || (best != null && rtt >= best)) continue;
        if (clock.applySample(serverTime: DateTime.fromMillisecondsSinceEpoch(ms.toInt(), isUtc: true), sent: sent, received: received)) {
          best = rtt;
          _lastSync = received;
        }
      }
    } catch (_) {
      // Temporary offline/auth switch: keep the last synchronized clock.
    } finally {
      repository.close();
    }
  }
}
