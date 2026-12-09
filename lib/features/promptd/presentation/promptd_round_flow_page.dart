import 'package:socialdeck/shared/server_game_clock.dart';
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:socialdeck/design_system/index.dart';

import '../domain/promptd_vote_models.dart';
import 'reveal/promptd_scenario_reveal_view.dart';
import 'package:socialdeck/features/promptd/presentation/announcement/promptd_announcement_view.dart';
import 'results/promptd_results_phase_view.dart';
import 'voting/promptd_voting_phase_view.dart';

class PromptdRoundFlowPage extends StatefulWidget {
  const PromptdRoundFlowPage({
    super.key,
    required this.scenario,
    required this.results,
    this.currentPlayerId,
    this.presentationStartedAt,
    this.resultsStartedAt,
    this.requireFinalizedResults = false,
    this.votingDurationSeconds = 15,
    this.revealWindowSeconds = 15,
    this.secondsLeft,
    this.savedSubmissionId,
    this.display,
    this.roundAmount,
    this.onVoteSelected,
    this.onRoundFinished,
    this.profileFor,
  });

  final PromptdScenario scenario;
  final PromptdRoundResults results;
  final String? currentPlayerId;
  final DateTime? presentationStartedAt;
  final DateTime? resultsStartedAt;
  final bool requireFinalizedResults;

  final int votingDurationSeconds;
  final int revealWindowSeconds;

  // Seconds left on the server clock. The phone does not start its own.
  final int? secondsLeft;

  // The ballot already stored for this phone. The page applies it when
  // the match snapshot arrives, including after a reopen.
  final String? savedSubmissionId;

  /// Server result for this match. Null until the vote closes.
  final PromptdMatchDisplay? display;

  /// Host-chosen length of the game. The last round is this value.
  final int? roundAmount;

  final ValueChanged<String>? onVoteSelected;
  final VoidCallback? onRoundFinished;

  /// Builds a player's saved profile photo for vote chips and result faces.
  final Widget Function(String uid)? profileFor;

  // Builds the reveal sequence so the number of card stages matches
  // the match size: 2 for a pair, 3 for a throuple.
  static List<PromptdRevealStage> revealStagesForCount(int submissionCount) {
    return [
      PromptdRevealStage.prompt,
      PromptdRevealStage.minimized,
      if (submissionCount >= 1) PromptdRevealStage.firstCard,
      if (submissionCount >= 2) ...[
        PromptdRevealStage.transition,
        PromptdRevealStage.secondCard,
      ],
      if (submissionCount >= 3) ...[
        PromptdRevealStage.transition,
        PromptdRevealStage.thirdCard,
      ],
      PromptdRevealStage.finished,
    ];
  }

  static Duration cardRevealDuration(int count, int windowSeconds) {
    // Announcement 4s, prompt 3.5s, minimize .5s, transitions .5s,
    // final fade .5s and the design-system transition after it.
    final fixedMs = 4000 + 3500 + 500 + (count - 1) * 500 + 500 +
        SDeckMotionDuration.normal.inMilliseconds;
    final availableMs = windowSeconds * 1000 - fixedMs;
    final perCardMs = count > 0 ? availableMs ~/ count : 2500;
    return Duration(milliseconds: perCardMs < 2500 ? 2500 : perCardMs);
  }

  @override
  State<PromptdRoundFlowPage> createState() => _PromptdRoundFlowPageState();
}

class _PromptdRoundFlowPageState extends State<PromptdRoundFlowPage> {
  PromptdScreenPhase _phase = PromptdScreenPhase.votingIntroduction;

  PromptdRevealStage _revealStage = PromptdRevealStage.blank;

  String? _selectedSubmissionId;
  Timer? _timer;

  int _remainingSeconds = 15;
  bool _paused = false;
  bool _announcementVisible = false;
  bool _showScores = false;
  bool _showKillReveal = false;
  double _resultsOpacity = 1;

  final Map<String, int> _revealedVoteCounts = {};

  int _generation = 0;
  Duration _timelineCursor = Duration.zero;

  @override
  void initState() {
    super.initState();
    _remainingSeconds = widget.secondsLeft ?? widget.votingDurationSeconds;
    _selectedSubmissionId = widget.savedSubmissionId;
    if (widget.resultsStartedAt != null) {
      _startFinalResults();
    } else {
      _startSequence();
    }
  }

  @override
  void didUpdateWidget(covariant PromptdRoundFlowPage oldWidget) {
    super.didUpdateWidget(oldWidget);

    if (oldWidget.scenario.id != widget.scenario.id) {
      _generation++;
      _timer?.cancel();

      _announcementVisible = false;
      _phase = PromptdScreenPhase.votingIntroduction;
      _revealStage = PromptdRevealStage.blank;
      _selectedSubmissionId = widget.savedSubmissionId;
      _remainingSeconds = widget.secondsLeft ?? widget.votingDurationSeconds;
      _paused = false;
      _showScores = false;
      _showKillReveal = false;
      _resultsOpacity = 1;
      _revealedVoteCounts.clear();

      _startSequence();
      return;
    }

    if (widget.resultsStartedAt != null &&
        oldWidget.resultsStartedAt != widget.resultsStartedAt) {
      _startFinalResults();
      return;
    }
    // The match listener delivered a ballot. Do not send it again.
    final saved = widget.savedSubmissionId;
    if (saved != null &&
        saved != oldWidget.savedSubmissionId &&
        saved != _selectedSubmissionId) {
      setState(() => _selectedSubmissionId = saved);
    }
    final left = widget.secondsLeft;
    if (left == null || left == oldWidget.secondsLeft) return;
    if (left <= 0 && _phase == PromptdScreenPhase.voting) {
      _finishVoting(_generation);
      return;
    }
    setState(() => _remainingSeconds = left);
  }

  @override
  void dispose() {
    _generation++;
    _timer?.cancel();
    super.dispose();
  }

  Future<bool> _wait(Duration duration, int generation) async {
    final began = widget.presentationStartedAt;
    if (began != null) {
      _timelineCursor += duration;
      final deadline = began.add(_timelineCursor);
      while (ServerGameClock.instance.now().isBefore(deadline)) {
        if (!mounted || generation != _generation) return false;
        await Future<void>.delayed(const Duration(milliseconds: 50));
      }
      return mounted && generation == _generation;
    }
    _timelineCursor += duration;
    var elapsed = Duration.zero;

    while (elapsed < duration) {
      if (!mounted || generation != _generation) {
        return false;
      }

      if (_paused) {
        await Future<void>.delayed(SDeckMotionDuration.quick);
        continue;
      }

      final remaining = duration - elapsed;
      final step =
          remaining < SDeckMotionDuration.quick
              ? remaining
              : SDeckMotionDuration.quick;

      await Future<void>.delayed(step);
      elapsed += step;
    }

    return mounted && generation == _generation;
  }

  Future<void> _startSequence() async {
    final generation = ++_generation;
    _timelineCursor = Duration.zero;

    if (!await _wait(const Duration(milliseconds: 500), generation)) return;
    setState(() => _announcementVisible = true);
    if (!await _wait(const Duration(milliseconds: 3500), generation)) return;

    setState(() {
      _phase = PromptdScreenPhase.scenarioReveal;
    });

    final stages = PromptdRoundFlowPage.revealStagesForCount(
      widget.scenario.submissions.length,
    );

    final cardDuration = PromptdRoundFlowPage.cardRevealDuration(
      widget.scenario.submissions.length, widget.revealWindowSeconds,
    );
    for (final stage in stages) {
      final duration = switch (stage) {
        PromptdRevealStage.prompt => const Duration(milliseconds: 3500),
        PromptdRevealStage.minimized => const Duration(milliseconds: 500),
        PromptdRevealStage.firstCard => cardDuration,
        PromptdRevealStage.transition => const Duration(milliseconds: 500),
        PromptdRevealStage.secondCard => cardDuration,
        PromptdRevealStage.thirdCard => cardDuration,
        PromptdRevealStage.finished => const Duration(milliseconds: 500),
        PromptdRevealStage.blank => SDeckMotionDuration.normal,
      };

      setState(() {
        _revealStage = stage;
      });
      if (!await _wait(duration, generation)) return;
    }

    if (!await _wait(SDeckMotionDuration.normal, generation)) {
      return;
    }

    // Keep the shared opening time even when one player returns mid-reveal.
    final padding =
        Duration(seconds: widget.revealWindowSeconds) - _timelineCursor;
    if (padding > Duration.zero && !await _wait(padding, generation)) return;
    setState(() {
      _phase = PromptdScreenPhase.voting;
    });

    _startVotingTimer(generation);
  }

  void _startVotingTimer(int generation) {
    _timer?.cancel();

    if (_remainingSeconds <= 0) {
      _finishVoting(generation);
      return;
    }

    if (widget.secondsLeft != null) return;
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted || generation != _generation) {
        timer.cancel();
        return;
      }

      if (_paused) return;

      if (_remainingSeconds <= 1) {
        timer.cancel();
        _finishVoting(generation);
      } else {
        setState(() {
          _remainingSeconds--;
        });
      }
    });
  }

  void _finishVoting(int generation) {
    if (!mounted || generation != _generation) return;

    setState(() {
      _remainingSeconds = 0;
      _phase = PromptdScreenPhase.revealingVotes;
      _revealedVoteCounts.clear();
    });

    if (widget.presentationStartedAt != null) {
      _timelineCursor = Duration(
        seconds: widget.votingDurationSeconds + widget.revealWindowSeconds,
      );
    }
    if (!widget.requireFinalizedResults) _runVoteReveal(generation);
  }

  void _startFinalResults() {
    _selectedSubmissionId = widget.savedSubmissionId;
    _generation++;
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(milliseconds: 100), (_) {
      if (mounted) setState(_applyFinalResults);
    });
    _applyFinalResults();
  }

  void _applyFinalResults() {
    final started = widget.resultsStartedAt;
    if (started == null) return;
    final ms =
        ServerGameClock.instance.now().difference(started).inMilliseconds;
    var cursor = 1500;
    _revealedVoteCounts.clear();
    for (final entry in widget.results.entries) {
      for (var i = 0; i < entry.voterIds.length; i++) {
        cursor += 600;
        if (ms >= cursor) {
          _revealedVoteCounts[entry.submissionId] = i + 1;
        }
      }
      if (entry.voterIds.isNotEmpty) cursor += 2000;
    }
    final pointsAt = cursor + 3000;
    _phase =
        ms < pointsAt
            ? PromptdScreenPhase.revealingVotes
            : PromptdScreenPhase.results;
    _showScores = ms >= pointsAt;
    // Match the server: 500ms out + 500ms in, six seconds fully visible.
    final exitAt = pointsAt + 1000 + 6000;
    _resultsOpacity = (1 - (ms - exitAt) / 600).clamp(0.0, 1.0);
    _showKillReveal = false;
  }

  Future<void> _runVoteReveal(int generation) async {
    // Keep the supplied result data as the source of truth.
    // Each voter ID represents one marker to reveal.
    final voteOrder = <String>[];

    for (final entry in widget.results.entries) {
      for (var i = 0; i < entry.voterIds.length; i++) {
        voteOrder.add(entry.submissionId);
      }
    }

    // Allow the voting screen to settle before the reveal.
    if (!await _wait(SDeckMotionDuration.slow, generation)) {
      return;
    }

    // Reveal one vote at a time.
    for (final submissionId in voteOrder) {
      if (!await _wait(SDeckMotionDuration.normal, generation)) {
        return;
      }

      setState(() {
        _revealedVoteCounts[submissionId] =
            (_revealedVoteCounts[submissionId] ?? 0) + 1;
      });
    }

    // Hold the completed vote totals briefly.
    if (!await _wait(SDeckMotionDuration.pause, generation)) {
      return;
    }

    setState(() {
      _phase = PromptdScreenPhase.results;
    });

    if (!await _wait(SDeckMotionDuration.slow, generation)) {
      return;
    }

    setState(() {
      _showKillReveal = true;
    });

    if (!await _wait(SDeckMotionDuration.slow, generation)) {
      return;
    }

    setState(() {
      _showScores = true;
    });
  }

  void _selectVote(String id) {
    if (_paused ||
        widget.scenario.submissions.any(
          (s) => s.playerId == widget.currentPlayerId,
        ) ||
        _phase != PromptdScreenPhase.voting) {
      return;
    }

    setState(() {
      _selectedSubmissionId = id;
    });

    widget.onVoteSelected?.call(id);
  }

  void _togglePause() {
    setState(() {
      _paused = !_paused;
    });
  }

  @override
  Widget build(BuildContext context) {
    final content = switch (_phase) {
      PromptdScreenPhase.votingIntroduction => PromptdAnnouncementView(
        title: 'Voting Time!',
        message: 'Choose your favorite submission for each prompt.',
        artwork: SDeckPromptdAssets.votingTime,
      ),

      PromptdScreenPhase.scenarioReveal => PromptdScenarioRevealView(
        scenario: widget.scenario,
        stage: _revealStage,
        onPause: _togglePause,
      ),

      PromptdScreenPhase.voting => PromptdVotingPhaseView(
        scenario: widget.scenario,
        remainingSeconds: widget.secondsLeft ?? _remainingSeconds,
        selectedSubmissionId: _selectedSubmissionId,
        currentPlayerId: widget.currentPlayerId,
        votingLocked: _paused,
        profileFor: widget.profileFor,
        onVoteSelected: _selectVote,
        onPause: _togglePause,
      ),

      PromptdScreenPhase.revealingVotes => PromptdVotingPhaseView(
        scenario: widget.scenario,
        remainingSeconds: 0,
        selectedSubmissionId: _selectedSubmissionId,
        currentPlayerId: widget.currentPlayerId,
        votingLocked: true,
        revealVotes: true,
        voteCounts: _revealedVoteCounts,
        voterIds: {
          for (final entry in widget.results.entries)
            entry.submissionId: entry.voterIds,
        },
        profileFor: widget.profileFor,
        onPause: _togglePause,
      ),

      PromptdScreenPhase.results => PromptdResultsPhaseView(
        scenario: widget.scenario,
        results: widget.results,
        display: widget.display,
        viewerId: widget.currentPlayerId,
        showVoteMarkers: true,
        showFinalScores: _showScores,
        showKillReveal: _showKillReveal,
        profileFor: widget.profileFor,
        onContinue: widget.onRoundFinished,
      ),
    };

    return Scaffold(
      backgroundColor: context.semantic.surface,
      body: Stack(
        children: [
          Positioned.fill(
            child: Opacity(
              opacity: _resultsOpacity,
              child: AnimatedSwitcher(
                duration: Duration(
                  milliseconds:
                      _phase == PromptdScreenPhase.results ? 1000 : 800,
                ),
                transitionBuilder:
                    (child, animation) => FadeTransition(
                      opacity: animation.drive(
                        CurveTween(
                          curve: const Interval(
                            0.5,
                            1,
                            curve: Curves.easeInOut,
                          ),
                        ),
                      ),
                      child: child,
                    ),
                switchInCurve: SDeckMotionCurve.easeInOut,
                switchOutCurve: SDeckMotionCurve.easeInOut,
                layoutBuilder: (currentChild, previousChildren) {
                  return Stack(
                    fit: StackFit.expand,
                    children: [
                      ...previousChildren,
                      if (currentChild != null) currentChild,
                    ],
                  );
                },
                child: KeyedSubtree(
                  key: ValueKey(
                    _phase == PromptdScreenPhase.revealingVotes
                        ? PromptdScreenPhase.voting
                        : _phase,
                  ),
                  child:
                      _phase == PromptdScreenPhase.votingIntroduction
                          ? AnimatedOpacity(
                            opacity: _announcementVisible ? 1 : 0,
                            duration: const Duration(milliseconds: 500),
                            child: content,
                          )
                          : content,
                ),
              ),
            ),
          ),

          if (_paused)
            Positioned.fill(
              child: ColoredBox(
                color: Colors.black.withValues(alpha: .45),
                child: Center(
                  child: Card(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Text('Paused'),
                          const SizedBox(height: 16),
                          FilledButton(
                            onPressed: _togglePause,
                            child: const Text('Resume'),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
