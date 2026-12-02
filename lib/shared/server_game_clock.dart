/// Server-corrected time shared by all test players on this device.
/// A monotonic clock prevents phone clock changes from moving game deadlines.
class ServerGameClock {
  ServerGameClock({DateTime Function()? wallNow, Duration Function()? elapsed}) {
    final watch = Stopwatch()..start();
    _elapsed = elapsed ?? (() => watch.elapsed);
    _anchorTick = _elapsed();
    _anchor = (wallNow ?? DateTime.now)().toUtc();
  }
  static final instance = ServerGameClock();
  late final Duration Function() _elapsed;
  late DateTime _anchor;
  late Duration _anchorTick;
  bool synchronized = false;
  Duration get tick => _elapsed();
  DateTime now() => _anchor.add(tick - _anchorTick);

  bool applySample({required DateTime serverTime, required Duration sent,
      required Duration received}) {
    final rtt = received - sent;
    if (rtt.isNegative || rtt > const Duration(seconds: 5)) return false;
    _anchor = serverTime.toUtc().add(Duration(microseconds: rtt.inMicroseconds ~/ 2));
    _anchorTick = received;
    synchronized = true;
    return true;
  }
}
