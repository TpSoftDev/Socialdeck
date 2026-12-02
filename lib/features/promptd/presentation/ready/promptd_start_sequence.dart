import 'package:socialdeck/shared/server_game_clock.dart';
import 'dart:async';
import 'package:flutter/material.dart';
import '../introduction/introduction_phase_view.dart';
import 'game_start_countdown_view.dart';

/// Intro timing is presentation only. Readiness must come from saved match data.
/// The artwork is currently a placeholder; keep it visible while AI is pending.
class PromptdStartSequence extends StatefulWidget {
  const PromptdStartSequence({
    super.key,
    required this.ready,
    required this.onComplete,
    this.tutorial = false,
    this.startedAt,
    this.error,
    this.now,
  });
  final String? error;
  final DateTime? startedAt;
  final DateTime Function()? now;
  final bool ready;
  final bool tutorial;
  final VoidCallback onComplete;
  @override
  State<PromptdStartSequence> createState() => _PromptdStartSequenceState();
}

class _PromptdStartSequenceState extends State<PromptdStartSequence> {
  Timer? _timer;
  late final DateTime _startedAt;
  int _seconds = 5;
  int _phase = -1;
  bool _introDone = false, _completed = false, _slow = false;
  DateTime _now() => widget.now?.call() ?? ServerGameClock.instance.now();
  @override
  void initState() {
    super.initState();
    _startedAt = widget.startedAt ?? _now();
    _updateTime();
    _timer = Timer.periodic(const Duration(milliseconds: 100), (_) {
      if (mounted) setState(_updateTime);
    });
  }

  void _updateTime() {
    // Wall-clock elapsed time continues even while this player's page is gone.
    final ms = _now().difference(_startedAt).inMilliseconds.clamp(0, 1 << 40);
    _seconds = (5 - ms ~/ 1000).clamp(0, 5);
    _phase = ms < 5200 ? -1 : ms < 5500 ? 0 : ms < 7500 ? 1 : 2;
    _introDone = ms >= 11000;
    _slow = ms >= 60000;
    _finish();
  }

  void _finish() {
    if (_completed || !_introDone || (!widget.tutorial && !widget.ready)) {
      return;
    }
    _completed = true;

    // Completion can follow a stream update during the parent's build.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) widget.onComplete();
    });

  }

  @override
  void didUpdateWidget(covariant PromptdStartSequence oldWidget) {
    super.didUpdateWidget(oldWidget);
    _updateTime();
  }

  @override
  void dispose() {
    _timer?.cancel();

    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_phase < 0) return GameStartCountdownView(seconds: _seconds);
    return Column(
      children: [
        Expanded(
          child: SingleChildScrollView(child: IntroductionPhaseView(
            fadeDuration: const Duration(milliseconds: 500),
            showPresents: _phase >= 1,
            showArtwork: _phase >= 2,
          )),
        ),
        if ((_slow || widget.error != null) && !widget.ready)
          Padding(
            padding: const EdgeInsets.all(16),
            child: Text(
              widget.error ?? 'Round 1 prompts are not ready yet. The game has not started card selection.',
              textAlign: TextAlign.center,
            ),
          ),
      ],
    );
  }
}
