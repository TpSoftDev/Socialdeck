import 'dart:async';

import '../announcement/promptd_announcement_view.dart';
import '../conclusion/promptd_conclusion_view.dart';
import 'package:flutter/material.dart';
import 'package:socialdeck/design_system/index.dart';
import 'package:socialdeck/shared/server_game_clock.dart';
import '../../domain/promptd_standing.dart';
import 'standings_mapper.dart';
import 'standings_phase_view.dart';

// The parent refreshes on its existing shared-clock tick. Never restart a reveal
// when the dev switcher selects another account or a player reconnects.
class LiveStandingsView extends StatefulWidget {
  const LiveStandingsView({
    super.key,
    required this.standings,
    required this.startedAt,
    required this.round,
    required this.isFinal,
    this.isHost = false,
    this.busy = false,
    this.onPlayAgain,
    this.onChangeSettings,
    this.onBackToParty,
  });
  final List<PromptdStanding> standings;
  final DateTime startedAt;
  final int round;
  final bool isFinal;
  final bool isHost, busy;
  final VoidCallback? onPlayAgain, onChangeSettings, onBackToParty;
  @override
  State<LiveStandingsView> createState() => _LiveStandingsViewState();
}

class _LiveStandingsViewState extends State<LiveStandingsView> {
  Timer? _timer;
  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(milliseconds: 50), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final totalElapsed =
        ServerGameClock.instance
            .now()
            .difference(widget.startedAt)
            .inMilliseconds;
    if (widget.isFinal && totalElapsed < 4500) {
      final fadeIn = ((totalElapsed - 500) / 500).clamp(0.0, 1.0);
      final fadeOut = ((4500 - totalElapsed) / 500).clamp(0.0, 1.0);
      return Scaffold(
        body: SafeArea(
          child: Opacity(
            opacity: fadeIn < fadeOut ? fadeIn : fadeOut,
            child: PromptdAnnouncementView(
              title: 'Game Over!',
              message: 'The final standings are in!',
              artwork: SDeckPromptdAssets.gameOver,
            ),
          ),
        ),
      );
    }
    final elapsed = totalElapsed - (widget.isFinal ? 4500 : 0);
    final podium = widget.standings.where((p) => p.rank <= 3).length;
    final bars = ((elapsed - 1500) ~/ 600 + 1).clamp(0, podium);
    final contentStart = 1500 + podium * 600;
    final content = ((elapsed - contentStart) ~/ 700 + 1).clamp(
      0,
      widget.standings.length,
    );
    final readEnd = contentStart + widget.standings.length * 700 + 6000;
    if (widget.isFinal && elapsed >= readEnd + 500) {
      return Scaffold(
        body: SafeArea(
          child: AbsorbPointer(
            absorbing: widget.busy,
            child: Opacity(
              opacity: ((elapsed - readEnd - 500) / 500).clamp(0.0, 1.0),
              child: PromptdConclusionView(
                role:
                    widget.isHost
                        ? PromptdConclusionRole.host
                        : PromptdConclusionRole.player,
                onPlayAgain: widget.onPlayAgain,
                onChangeSettings: widget.onChangeSettings,
                onBackToParty: widget.onBackToParty,
              ),
            ),
          ),
        ),
      );
    }
    final opacity = (1 - (elapsed - readEnd) / 500).clamp(0.0, 1.0);
    return Scaffold(
      body: SafeArea(
        child: Opacity(
          opacity: opacity,
          child: StandingsPhaseView(
            entries: mapPromptdStandings(widget.standings),
            round: widget.isFinal ? 'Final' : 'Round ${widget.round}',
            showChrome: elapsed >= 500,
            showPlaceholder: elapsed >= 1000,
            revealedBars:
                elapsed < 1500 ? 0 : (bars > content ? bars : content),
            revealedContent: elapsed < contentStart ? 0 : content,
          ),
        ),
      ),
    );
  }
}
