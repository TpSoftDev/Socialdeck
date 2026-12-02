import 'dart:async';
import 'package:flutter/material.dart';
import 'package:socialdeck/features/promptd/presentation/ready/game_start_countdown_view.dart';
import 'package:socialdeck/features/promptd/presentation/introduction/introduction_phase_view.dart';
import 'package:socialdeck/features/promptd/presentation/round/round_introduction_phase_view.dart';

/// Isolated UI rehearsal: no authentication, party writes, or paid AI requests.
/// Production start/readiness wiring is deliberately separate from this fixture.
class GameStartPreviewPage extends StatefulWidget {
  const GameStartPreviewPage({super.key, this.autoStart = false});
  final bool autoStart;
  @override
  State<GameStartPreviewPage> createState() => _GameStartPreviewPageState();
}

class _GameStartPreviewPageState extends State<GameStartPreviewPage> {
  Timer? _stepTimer;
  Timer? _readyTimer;
  int _seconds = 5;
  int _phase = -1; // countdown, blank, presents, artwork, Round 1
  int _delay = 10; // -1 means manual completion
  bool _ready = false;
  bool _introFinished = false;
  bool _running = false;

  @override
  void initState() {
    super.initState();
    if (widget.autoStart) _start();
  }

  void _start() {
    _stepTimer?.cancel();
    _readyTimer?.cancel();
    setState(() {
      _seconds = 5;
      _phase = -1;
      _ready = false;
      _introFinished = false;
      _running = true;
    });
    if (_delay >= 0) {
      _readyTimer = Timer(Duration(seconds: _delay), _markReady);
    }
    _tick();
  }

  void _tick() {
    _stepTimer = Timer(const Duration(seconds: 1), () {
      if (!mounted) return;
      setState(() => _seconds--);
      if (_seconds > 0) {
        _tick();
      } else {
        // Five full seconds have elapsed; briefly show zero before fading in.
        _stepTimer = Timer(const Duration(milliseconds: 200), () => _intro(0));
      }
    });
  }

  void _intro(int phase) {
    if (!mounted) return;
    setState(() => _phase = phase);
    _stepTimer = Timer(
      phase == 2
          ? const Duration(seconds: 3)
          : const Duration(milliseconds: 800),
      () {
        if (!mounted) return;
        if (phase < 2) {
          _intro(phase + 1);
        } else {
          setState(() {
            _introFinished = true;
            if (_ready) _phase = 3;
          });
        }
      },
    );
  }

  void _markReady() {
    if (!mounted) return;
    setState(() {
      _ready = true;
      if (_introFinished) _phase = 3;
    });
  }

  @override
  void dispose() {
    _stepTimer?.cancel();
    _readyTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Game Start Preview')),
    body: SafeArea(
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Column(
              children: [
                const Text(
                  'Dev simulation only — no players or AI requests needed.',
                ),
                DropdownButton<int>(
                  value: _delay,
                  isExpanded: true,
                  items: const [
                    DropdownMenuItem(
                      value: 0,
                      child: Text('Prompts ready immediately'),
                    ),
                    DropdownMenuItem(
                      value: 10,
                      child: Text('Prompts ready after 10 seconds'),
                    ),
                    DropdownMenuItem(
                      value: 20,
                      child: Text('Prompts ready after 20 seconds'),
                    ),
                    DropdownMenuItem(
                      value: -1,
                      child: Text(
                        'Manual readiness — wait until I press ready',
                      ),
                    ),
                  ],
                  onChanged: (value) => setState(() => _delay = value!),
                ),
                Wrap(
                  spacing: 12,
                  children: [
                    FilledButton(
                      onPressed: _start,
                      child: Text(_running ? 'Replay' : 'Start preview'),
                    ),
                    TextButton(
                      onPressed: _running && !_ready ? _markReady : null,
                      child: const Text('Mark prompts ready'),
                    ),
                  ],
                ),
                Text(
                  !_running
                      ? 'Choose a scenario and start.'
                      : _phase == 3
                      ? 'Round 1 unlocked (preview only).'
                      : _ready
                      ? 'Prompts ready — finishing the introduction.'
                      : 'Waiting for simulated Round 1 prompts.',
                ),
              ],
            ),
          ),
          const Divider(),
          Expanded(
            child: Center(
              child: FittedBox(
                fit: BoxFit.contain,
                child: SizedBox(
                  width: 390,
                  height: 844,
                  child:
                      !_running
                          ? const Center(child: Text('Preview appears here.'))
                          : _phase == -1
                          ? GameStartCountdownView(seconds: _seconds)
                          : _phase == 3
                          ? const RoundIntroductionPhaseView(showRound: true)
                          : IntroductionPhaseView(
                            showPresents: _phase >= 1,
                            showArtwork: _phase >= 2,
                          ),
                ),
              ),
            ),
          ),
        ],
      ),
    ),
  );
}
