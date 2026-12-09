import 'round/waiting_free_phase_view.dart';
import 'round/waiting_plus_phase_view.dart';
import 'package:socialdeck/features/decks/providers/decks_providers.dart';
import '../domain/promptd_resume.dart';
import 'standings/live_standings_view.dart';
import 'package:socialdeck/features/promptd/domain/promptd_vote_models.dart';
import 'package:socialdeck/features/promptd/data/server_time_sync.dart';
import 'package:socialdeck/shared/server_game_clock.dart';
import 'package:socialdeck/shared/session_save_guard.dart';
import 'package:socialdeck/features/promptd/data/game_preparation_repository.dart';
/*------------------------- promptd_play_page.dart --------------------------*/
// The screen opened after Start. It watches the emulator game and shows
// the introduction, the round introduction, then the hand or waiting.
// Pressing a card uses the Selecting Card screen: blue, lifted, then
// down on the image. The hand stays editable until the shared deadline.
// A saved slot restores the selected card. The backend supplies
// the round, the opponent, the clock, and the saved pick.
// A vote tap sends this phone's ballot. The server stores that ballot.
// The finalized pair document is written when the round closes.
//
// Usage:
//   PromptdPlayPage(gameId: gameId)
/*--------------------------------------------------------------------------*/

//-------------------------------- Imports --------------------------------//
import 'dart:async';
import 'exit_promptd_game.dart';
import 'package:socialdeck/features/promptd/presentation/ready/promptd_start_sequence.dart';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:socialdeck/features/promptd/domain/promptd_standing.dart';
import 'package:socialdeck/features/profile/domain/profile_data_state.dart';
import 'package:socialdeck/features/profile/providers/profile_data_provider.dart';
import 'package:socialdeck/design_system/index.dart';
import 'package:socialdeck/features/party/domain/party_models.dart';
import 'package:socialdeck/features/party/providers/party_providers.dart';
import 'package:socialdeck/features/promptd/domain/promptd_ballot.dart';
import 'package:socialdeck/features/promptd/domain/promptd_vote_handoff.dart';
import 'package:socialdeck/features/promptd/presentation/introduction/introduction_phase_view.dart';
import 'package:socialdeck/features/promptd/presentation/introduction/introduction_tutorial_phase_view.dart';
import 'package:socialdeck/features/promptd/presentation/promptd_round_flow_page.dart';
import 'package:socialdeck/features/promptd/presentation/round/round_introduction_phase_view.dart';
import 'package:socialdeck/features/promptd/presentation/round/selecting_card_phase_view.dart';
import 'package:socialdeck/features/promptd/providers/promptd_game_actions_provider.dart';
import 'package:socialdeck/features/promptd/providers/promptd_game_provider.dart';
import 'package:socialdeck/shared/providers/auth_state_provider.dart';

//---------------------------- PromptdPlayPage -----------------------------//
class PromptdPlayPage extends ConsumerStatefulWidget {
  const PromptdPlayPage({super.key, required this.gameId});

  final String gameId;

  @override
  ConsumerState<PromptdPlayPage> createState() => _PromptdPlayPageState();
}

class _PromptdPlayPageState extends ConsumerState<PromptdPlayPage> {
  // 0 introduction, 1 round introduction, 2 the hand or waiting.
  int _place = 0;
  bool _startFinished = false;
  bool _clockChecked = ServerGameClock.instance.synchronized;
  bool _leavingTemporaryEnd = false;
  int? _requestedPreparationRound;
  String? _preparationError;
  // Compatibility for games created before the server started writing startedAt.
  // Key by game, not active account: switching cannot start a new countdown.
  static final Map<String, DateTime> _legacyStarts = {};
  static final Map<String, DateTime> _roundIntros = {};
  int _round = 0;
  int _voteMatchIndex = 0;
  int? _voteRound;
  int? _shownRound;
  int? _closeRequestedRound;
  int? _pickOpenedRound;
  String? _voteCloseMatch;
  bool _followedTutorial = false;
  bool _finishingGame = false;
  bool _tutorialClosed = false;
  Timer? _hold;
  Timer? _clock;

  static const _tutorialSlides = <(String, String)>[
    ('Here are the rules...', 'Quickly summarized.'),
    ('You get a prompt.', 'You get a bit of time to read it.'),
    ('Match it with a card.', 'Place a card in the middle before time runs out.'),
    (
      'Vote for your favorites.',
      'Support other players in their battles or be penalized.',
    ),
    (
      'Climb the leaderboard.',
      'Grow in points and see how you stand amongst your peers.',
    ),
    (
      'Final Tournament',
      'Play in a bracket tournament against everyone and earn double points.',
    ),
  ];

  Future<void> _finishGame(String mode) async {
    if (_finishingGame) return;
    setState(() => _finishingGame = true);
    final repository = GamePreparationRepository();
    try {
      await repository.call('finishPromptdGame', '', data: {'gameId': widget.gameId, 'mode': mode});
      if (mounted) Navigator.of(context).pop(mode);
    } catch (error) {
      if (mounted) {
        setState(() => _finishingGame = false);
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Could not return to the party. Please try again.')));
      }
    } finally { repository.close(); }
  }

  @override
  void initState() {
    super.initState();
    _clockChecked = ServerGameClock.instance.synchronized;
    unawaited(ServerTimeSync.refresh().then((_) {
      if (mounted) setState(() => _clockChecked = true);
    }));
    _clock = Timer.periodic(const Duration(milliseconds: 100), (_) {
      unawaited(ServerTimeSync.refresh());
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _hold?.cancel();
    _clock?.cancel();
    super.dispose();
  }

  // The round introduction's own frames: blank, the round, blank, opponent.
  void _advanceRound() {
    _hold?.cancel();
    final round = ref.read(promptdGameProvider(widget.gameId)).asData?.value?.currentRound ?? 1;
    final began = _roundIntros.putIfAbsent('${widget.gameId}:$round', ServerGameClock.instance.now);
    // Allow 500ms fades and three seconds of fully visible reading time.
    void update() {
      if (!mounted || _place != 1) return;
      final elapsed = ServerGameClock.instance.now().difference(began).inMilliseconds;
      final frame = elapsed < 300 ? 0
          : elapsed < 3800 ? 1
          : elapsed < 4500 ? 2
          : elapsed < 7000 ? 3
          : elapsed < 7500 ? 4 : 5;
      setState(() {
        _round = frame.clamp(0, 4);
        if (frame >= 5) _place = 2;
      });
      if (frame >= 5) _hold?.cancel();
    }
    _hold = Timer.periodic(const Duration(milliseconds: 100), (_) => update());
    // Run after the current build to avoid changing state while rendering.
    WidgetsBinding.instance.addPostFrameCallback((_) => update());
  }

  int _handSeconds(PromptdGameState? game) {
    final ends = game?.pickEndsAt;
    if (ends == null) return game?.actionSeconds ?? 20;
    return _secondsLeft(ends).clamp(0,game?.actionSeconds ?? 20);
  }

  int _secondsLeft(DateTime ends) {
    final seconds = (ends.difference(ServerGameClock.instance.now()).inMilliseconds / 1000).ceil();
    if (seconds < 0) return 0;

    return seconds;
  }

  @override
  Widget build(BuildContext context) {
    final game = ref.watch(promptdGameProvider(widget.gameId)).asData?.value;
    final uid = ref.watch(currentUserProvider)?.uid;
    if (!_clockChecked) {
      return const Scaffold(body: SafeArea(child: IntroductionPhaseView()));
    }
    if (game != null && !game.currentRoundPromptsReady && _requestedPreparationRound != game.currentRound) {
      _requestedPreparationRound = game.currentRound;
      WidgetsBinding.instance.addPostFrameCallback((_) async {
        if (!mounted) return;
        final repository = GamePreparationRepository();
        try {
          await repository.call('ensurePromptdPreparation', game.partyId);
        } catch (_) {
          if (mounted) setState(() => _preparationError = 'Could not start AI preparation. Return to the lobby and retry.');
        } finally { repository.close(); }
      });
    }


    // Re-enter an already running round without restarting its introduction.
    // A fresh game has no pick clock until its introduction is complete.
    final resumed =
        game != null &&
        (game.currentRound > 1 ||
            game.pickEndsAt != null ||
            (game.phase != 'picking' && game.phase != 'tutorial'));
    if (resumed) _startFinished = true;
    if (!_startFinished) {
      return Scaffold(
        backgroundColor: context.semantic.surface,
        body: SafeArea(
          child:
              game == null
                  ? const IntroductionPhaseView()
                  : PromptdStartSequence(
                    key: ValueKey(widget.gameId),
                    startedAt: game.startedAt ?? _legacyStarts.putIfAbsent(
                widget.gameId, ServerGameClock.instance.now),
              tutorial: game.phase == 'tutorial',
                    ready: game.currentRoundPromptsReady,
                  error: _preparationError,
                    onComplete: () {
                      if (!mounted) return;
                      setState(() {
                        _startFinished = true;
                        if (game.phase != 'tutorial') _place = 1;
                      });
                      if (game.phase != 'tutorial') _advanceRound();
                    },
                  ),
        ),
      );
    }


    if (game != null && game.phase == 'tutorial') {
      _followedTutorial = true;
      _hold?.cancel();
      final ends = game.tutorialEndsAt;
      if (ends != null && ServerGameClock.instance.now().isAfter(ends) && !_tutorialClosed) {
        _tutorialClosed = true;
        unawaited(
          ref
              .read(promptdGameActionsProvider)
              .closeTutorialIfReady(widget.gameId)
              .catchError((_) {
                if (mounted) _tutorialClosed = false;
              }),
        );
      }
      return Scaffold(
        backgroundColor: context.semantic.surface,
        body: SafeArea(child: _tutorialView(game, uid)),
      );
    }
    // Tutorial completion must not unlock cards before every matchup has text.
    if (game != null &&
        game.phase == 'picking' &&
        game.pickEndsAt == null &&
        !game.currentRoundPromptsReady) {
      return Scaffold(
        backgroundColor: context.semantic.surface,
        body: const SafeArea(
          child: IntroductionPhaseView(showPresents: true, showArtwork: true),
        ),
      );
    }
    if (_followedTutorial &&
        game != null &&
        game.phase == 'picking' &&
        _place < 1) {
      _followedTutorial = false;
      _place = 1;
      _advanceRound();
    }

    if (game != null && game.phase == 'completed') {
      if (!_finishingGame && !_leavingTemporaryEnd) {
        _leavingTemporaryEnd = true;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) Navigator.of(context).pop('lobby');
        });
      }
      return Scaffold(backgroundColor: context.semantic.surface);
    }
    if (game != null && game.phase == 'standings' && game.standingsStartedAt != null) {
      final end=game.standingsEndsAt;
      if(end != null && !ServerGameClock.instance.now().isBefore(end) && _voteCloseMatch != 'standings') {
        _voteCloseMatch='standings';
        unawaited(() async {
          try { await ref.read(promptdGameActionsProvider).closeVoteIfReady(widget.gameId); } catch (_) {}
          await Future<void>.delayed(const Duration(seconds:1));
          if(mounted) setState(()=>_voteCloseMatch=null);
        }());
      }
      return LiveStandingsView(standings:_withPhotos(game.standings),startedAt:game.standingsStartedAt!,
        round:game.currentRound,isFinal:game.currentRound==game.roundAmount,
        isHost: ref.watch(partyByIdProvider(game.partyId)).asData?.value?.hostId == uid,
        busy: _finishingGame,
        onPlayAgain: () => _finishGame('replay'),
        onChangeSettings: () => _finishGame('settings'),
        onBackToParty: () => _finishGame('lobby'));
    }

    if (game != null && game.phase == 'final-two') {
      // Temporary live-flow exit. Keep the frontend announcement in Dev Tools
      // while the final-results flow is reviewed separately with the team.
      if (!_leavingTemporaryEnd) {
        _leavingTemporaryEnd = true;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted) return;
          exitPromptdGame(context);
        });
      }
      return Scaffold(backgroundColor: context.semantic.surface);
    }

    if (game != null &&
        game.phase == 'picking' &&
        _shownRound != null &&
        game.currentRound > _shownRound!) {
      _place = 1;
      _round = 0;
      _advanceRound();
    }
    if (game != null) _shownRound = game.currentRound;

    if (game != null && (game.phase == 'voting' || game.phase == 'results') && game.payload.isNotEmpty) {
      if (_voteRound != game.currentRound) {
        _voteRound = game.currentRound;
        _voteMatchIndex = 0;
      }
      final serverIndex = game.currentVoteMatchId == null
          ? -1
          : game.payload.indexWhere(
              (match) => match.matchId == game.currentVoteMatchId,
            );
      if (serverIndex >= 0) _voteMatchIndex = serverIndex;
      final index = _voteMatchIndex < game.payload.length
          ? _voteMatchIndex
          : game.payload.length - 1;
      final party = ref.watch(partyByIdProvider(game.partyId)).asData?.value;
      final playerNames = <String, String>{
        if (party != null)
          for (final entry in party.members.entries)
            entry.key: entry.value.name,
      };
      final scenario = promptdScenarioFromMatch(
        match: game.payload[index],
        roundNumber: game.currentRound,
        matchIndex: index,
        brightness: Theme.of(context).brightness,
        playerNames: playerNames,
      );
      final matchId = game.payload[index].matchId;
      final voteSeconds = game.voteEndsAt == null
          ? null
          : _secondsLeft(game.voteEndsAt!);
      // A close in the last second can return before the server clock.
      // Call again while this match still has no result document. The
      // Results frame has no separate control for that wait.
      if (((game.phase == 'voting' && voteSeconds == 0) ||
              (game.phase == 'results' && game.resultsEndsAt != null && !ServerGameClock.instance.now().isBefore(game.resultsEndsAt!))) &&
          game.currentVoteMatchId != null &&
          _voteCloseMatch != game.currentVoteMatchId) {
        final matchId = game.currentVoteMatchId!;
        _voteCloseMatch = matchId;
        unawaited(() async {
          try {
            await ref
                .read(promptdGameActionsProvider)
                .closeVoteIfReady(widget.gameId);
          } catch (_) {}
          await Future<void>.delayed(const Duration(milliseconds: 400));
          if (!mounted) return;
          setState(() {
            if (_voteCloseMatch == matchId) _voteCloseMatch = null;
          });
        }());
      }
      return PromptdRoundFlowPage(
        key: ValueKey('vote-${game.currentRound}-$index'),
        profileFor: _profileAvatar,
        presentationStartedAt: (game.voteOpensAt ?? game.voteEndsAt)?.subtract(Duration(seconds: game.voteRevealSeconds)),
        revealWindowSeconds: game.voteOpensAt == null ? 0 : game.voteRevealSeconds,
        votingDurationSeconds: game.actionSeconds ?? 15,
        scenario: scenario,
        requireFinalizedResults: true,
        // The game and results arrive through separate Firestore listeners.
        // Wait for this match's finalized data before revealing scores.
        resultsStartedAt: game.displays[matchId] == null ? null : game.resultsStartedAt,
        results: PromptdRoundResults(
          entries: [for (final submission in scenario.submissions) PromptdVoteResult(
            submissionId: submission.id,
            voterIds: [for (final e in (game.displays[matchId]?.ballots ?? <String,String>{}).entries) if(e.value == submission.playerId) e.key],
            points: game.displays[matchId]?.scoreChanges[submission.playerId] ?? 0,
          )],
          playerScoreChange: game.displays[matchId]?.scoreChanges[uid] ?? 0,
        ),
        currentPlayerId: uid,
        secondsLeft: voteSeconds?.clamp(0, game.actionSeconds ?? 15),
        savedSubmissionId: uid == null ? null : game.ballots[matchId]?[uid],
        display: game.displays[matchId],
        roundAmount: game.roundAmount,
        onVoteSelected: (submissionPlayerId) {
          // A player in this match cannot store a ballot. The server checks too.
          if (uid == null || matchId.isEmpty) return;
          final players = [
            for (final slot in game.payload[index].slots) slot.playerId,
          ];
          if (!promptdCanVote(matchPlayers: players, voterId: uid)) return;
          unawaited(
            ref
                .read(promptdGameActionsProvider)
                .castVote(
                  gameId: widget.gameId,
                  round: game.currentRound,
                  matchId: matchId,
                  submissionPlayerId: submissionPlayerId,
                )
                .catchError((_) {}),
          );
        },

      );
    }

    if (game != null && game.phase != 'voting') {
      _voteMatchIndex = 0;
      _voteRound = null;
      if (game.phase == 'picking') {
        final restored = promptdPickingPlace(
          currentPlace: _place,
          startFinished: _startFinished,
          pickEndsAt: game.pickEndsAt,
        );
        if (restored == 2) {
          _hold?.cancel();
          _place = 2;
        } else if (restored == 1 && _place == 0) {
          _place = 1;
          _advanceRound();
        }
      }
      if (game.phase == 'picking' &&
          game.pickEndsAt != null &&
          ServerGameClock.instance.now().isAfter(game.pickEndsAt!.add(const Duration(seconds: 5))) &&
          _closeRequestedRound != game.currentRound) {
        _closeRequestedRound = game.currentRound;
        unawaited(
          ref
              .read(promptdGameActionsProvider)
              .closePickIfReady(widget.gameId)
              .catchError((_) {
                if (mounted) _closeRequestedRound = null;
              }),
        );
      }
    }

    final Widget body = switch (_place) {
      0 => IntroductionPhaseView(
        showPresents: true,
        showArtwork: true,
      ),
      1 => RoundIntroductionPhaseView(
        showRound: _round == 1,
        showOpponent: _round == 3,
        roundTitle: 'Round ${game?.currentRound ?? 1}',
        roundBody: _roundBody(game?.currentRound ?? 1, game?.roundAmount),
        opponentName: _opponents(game, uid),
        opponentPhotoUrl: _opponentProfile(game, uid)?.photoUrl,
        opponentScale: _opponentProfile(game, uid)?.scale ?? 1,
        opponentPanX: _opponentProfile(game, uid)?.panX ?? 0,
        opponentPanY: _opponentProfile(game, uid)?.panY ?? 0,
        opponentRotation: _opponentProfile(game, uid)?.rotation ?? 0,
        showOpponentProfile: true,
        fadeDuration: const Duration(milliseconds: 500),
      ),
      _ => _PickOrWait(
        key: ValueKey("${widget.gameId}:${game?.currentRound}:$uid"),
        gameId: widget.gameId,
        game: game,
        uid: uid,
        secondsLeft: _handSeconds(game),
      ),
    };
    if (game != null &&
        game.phase == 'picking' &&
        _place >= 2 &&
        game.pickEndsAt == null &&
        _pickOpenedRound != game.currentRound) {
      // Start the shared reading phase; selection gets its own twenty seconds.
      _pickOpenedRound = game.currentRound;
      unawaited(
        ref.read(promptdGameActionsProvider).openPick(widget.gameId).catchError(
          (_) {
            if (mounted) _pickOpenedRound = null;
          },
        ),
      );
    }
    return Scaffold(
      backgroundColor: context.semantic.surface,
      body: SafeArea(child: body),
    );
  }

  Widget _profileAvatar(String id) {
    return SDeckProfileCardPlaceholder(
      userId: id,
      variant: SDeckProfileCardVariant.responsive,
    );
  }

  List<PromptdStanding> _withPhotos(List<PromptdStanding> standings) {
    return [
      for (final PromptdStanding standing in standings)
        _standingWithPhoto(standing, _savedProfile(standing.playerId)),
    ];
  }

  PromptdStanding _standingWithPhoto(
    PromptdStanding standing,
    ProfileDataState? profile,
  ) {
    return PromptdStanding(
      playerId: standing.playerId,
      playerName: standing.playerName,
      points: standing.points,
      rank: standing.rank,
      photoUrl: profile?.photoUrl,
      scale: profile?.scale ?? 1,
      panX: profile?.panX ?? 0,
      panY: profile?.panY ?? 0,
      rotation: profile?.rotation ?? 0,
    );
  }

  ProfileDataState? _opponentProfile(PromptdGameState? game, String? uid) {
    final String? id = _opponentId(game, uid);
    if (id == null) return null;
    return _savedProfile(id);
  }

  String? _opponentId(PromptdGameState? game, String? uid) {
    if (game == null || uid == null) return null;
    for (final slot in game.mine.slots) {
      if (slot.playerId != uid) return slot.playerId;
    }
    return null;
  }

  ProfileDataState? _savedProfile(String id) {
    return ref.watch(userProfileProvider(id)).asData?.value;
  }

  String _opponents(PromptdGameState? game, String? uid) {
    if (game == null || uid == null) return '';
    final party = ref.watch(partyByIdProvider(game.partyId)).asData?.value;
    return game.mine.slots
        .where((slot) => slot.playerId != uid)
        .map((slot) => party?.members[slot.playerId]?.name ?? slot.playerName)
        .join(' and ');
  }

  Widget _tutorialView(PromptdGameState game, String? uid) {
    final started = game.tutorialStartedAt ?? ServerGameClock.instance.now();
    final elapsed = ServerGameClock.instance.now().difference(started);
    final intro = elapsed < const Duration(seconds: 11);
    final intoTutorial = elapsed - const Duration(seconds: 11);
    // Fit every tutorial slide into the remaining authoritative server window.
    final tutorialMs = ((game.tutorialEndsAt?.difference(started).inMilliseconds ?? 44000) - 11000).clamp(1, 1 << 30);
    final progress = intro
        ? 0.0
        : (intoTutorial.inMilliseconds / tutorialMs).clamp(0.0, 1.0);
    final beat = intro ? 0 : (progress * 7).floor().clamp(0, 6);
    final finished = !intro && beat >= 6;
    final slide = finished ? null : _tutorialSlides[beat.clamp(0, 5)];
    final players = {
      for (final match in game.payload)
        for (final slot in match.slots) slot.playerId,
    };
    final skipCount = game.tutorialSkipVotes.length;
    final voted = uid != null && game.tutorialSkipVotes[uid] == true;
    final secondsLeft = intro
        ? (tutorialMs / 1000).ceil()
        : ((tutorialMs - intoTutorial.inMilliseconds) / 1000).ceil().clamp(0, 40);
    return IntroductionTutorialPhaseView(
      showPresents: elapsed >= const Duration(milliseconds: 1200),
      showArtwork: elapsed >= const Duration(milliseconds: 2400),
      tutorial: !intro,
      showChrome: !intro,
      showTutorial: !intro,
      showScript: !intro,
      title: finished ? "Let's get prompting!" : slide!.$1,
      body: finished ? null : slide!.$2,
      remainingLabel: intro ? '' : '${secondsLeft}s',
      progress: progress,
      skipLabel: 'Skip $skipCount/${players.length}',
      onSkip: voted
          ? null
          : () {
              ref
                  .read(promptdGameActionsProvider)
                  .voteSkipTutorial(widget.gameId);
            },
    );
  }

  // The bracket line is the last round. A later round that is not last
  // is another chance. The opening round keeps the pick instruction.
  String _roundBody(int round, int? roundAmount) {
    if (roundAmount != null && round == roundAmount && round > 1) {
      return 'Earn double points in a bracket tournament. Make it count!';
    }
    if (roundAmount != null && round > 1 && round < roundAmount) {
      return 'Another chance to enter the lead.';
    }
    return 'You have 20 seconds to choose and place your card.';
  }
}

//------------------------------ _PickOrWait --------------------------------//
// Same poses as the tested room: 0 none, 1 blue, 2 lifted, 3 down on
// the image, 4 back in the hand. The server pick is written when the
// card is down, and cleared when it goes back.
class _PickOrWait extends ConsumerStatefulWidget {
  const _PickOrWait({
    super.key,
    required this.gameId,
    required this.game,
    required this.uid,
    required this.secondsLeft,
  });

  final String gameId;
  final PromptdGameState? game;
  final String? uid;
  final int secondsLeft;

  @override
  ConsumerState<_PickOrWait> createState() => _PickOrWaitState();
}

class _PickOrWaitState extends ConsumerState<_PickOrWait> {
  int _pose = 0;
  int? _selected;
  int? _placedIndex;
  Timer? _hold;

  bool _promptReveal = true;
  bool _waiting = false;

  @override
  void dispose() {
    _hold?.cancel();
    super.dispose();
  }

  // Restore the waiting screen for a saved card after reconnecting.
  void _sync(String? placed, List<PartyCard> cards) {
    if (placed == null || placed.isEmpty) return;
    if (_pose != 0) return;
    final index = cards.indexWhere((card) => card.imageUrl == placed);
    if (index >= 0) {
      _pose = 3;
      _selected = index;
      _waiting = true;
    }
  }

  void _write(String? imagePath) {
    final actions = ref.read(promptdGameActionsProvider);
    unawaited(SessionSaveGuard.instance.run(
      () => actions.writePick(widget.gameId, imagePath),
    ).catchError((_) {}));
  }

  void _place(int index, String imageUrl) {
    if (_promptReveal || widget.secondsLeft <= 0) return;
    _hold?.cancel();
    setState(() {
      _selected = index;
      _placedIndex = null;
      _pose = 1;
    });
    _write(imageUrl);
    _advancePose(imageUrl);
  }

  // Save the intent before animation so switching cannot discard a selected card.
  // Show the frontend waiting screen after placement; Back reopens the hand.
  void _advancePose(String imageUrl) {
    _hold?.cancel();
    _hold = Timer(SDeckMotionDuration.pause + SDeckMotionDuration.normal, () {
      if (!mounted || widget.secondsLeft <= 0) return;
      if (_pose < 3) {
        setState(() => _pose++);
        _advancePose(imageUrl);
        return;
      }
      setState(() => _waiting = true);
    });
  }

  // Same put-back as the frontend: one place to the right, still selected.
  void _putBack() {
    if (_pose != 3 || widget.secondsLeft == 0 || _selected == null) return;
    _hold?.cancel();
    final int next = _selected! + 1;
    setState(() {
      _placedIndex = next > 6 ? 6 : next;
      _pose = 4;
    });
    _write(null);
  }

  @override
  Widget build(BuildContext context) {
    final game = widget.game;
    final uid = widget.uid;
    if (game == null || uid == null) {
      return const IntroductionPhaseView();
    }
    final opensAt = game.pickOpensAt ?? game.pickEndsAt?.subtract(const Duration(seconds: 20));
    _promptReveal = opensAt == null || ServerGameClock.instance.now().isBefore(opensAt);
    final party = ref.watch(partyByIdProvider(game.partyId)).asData?.value;
    final hand = ref.watch(partyHandProvider(game.partyId)).asData?.value;
    final opponents = game.mine.slots
        .where((slot) => slot.playerId != uid)
        .map((slot) => party?.members[slot.playerId]?.name ?? slot.playerName)
        .join(' and ');
    final placed = game.mine.slots
        .where((slot) => slot.playerId == uid)
        .map((slot) => slot.imagePath)
        .firstOrNull;
    final cards = hand?.cards ?? const <PartyCard>[];
    _sync(placed, cards);
    final left = widget.secondsLeft;
    final bool timesUp = left <= 0;
    final elapsedAfterPick = game.pickEndsAt == null
        ? 0
        : ServerGameClock.instance.now().difference(game.pickEndsAt!).inMilliseconds;
    final tilts = SDeckCardListSheet.designCards;
    final matchIndex = game.payload.indexWhere(
      (match) => match.slots.any((slot) => slot.playerId == uid),
    );
    if (_waiting) {
      final onBack = timesUp ? null : () {
        if (widget.secondsLeft <= 0) return;
        setState(() => _waiting = false);
      };
      final isPlus = ref.watch(isSocialdeckPlusProvider).valueOrNull ?? false;
      if (isPlus) {
        return WaitingPlusPhaseView(
          round: 'Round ${game.currentRound}',
          opposingPlayer: 'vs. $opponents',
          showChrome: !timesUp,
          showWait: !timesUp,
          showTimesUp: timesUp && elapsedAfterPick >= 500 && elapsedAfterPick < 4000,
          timerValue: '$left',
          timerType: left <= 5 ? SDeckTimerType.alert : SDeckTimerType.enlarged,
          onBackToCards: onBack,
        );
      }
      return WaitingFreePhaseView(
        round: 'Round ${game.currentRound}',
        opposingPlayer: 'vs. $opponents',
        showChrome: !timesUp,
        showWait: !timesUp,
        showTimesUp: timesUp && elapsedAfterPick >= 500 && elapsedAfterPick < 4000,
        timerValue: '$left',
        timerType: left <= 5 ? SDeckTimerType.alert : SDeckTimerType.enlarged,
        onBackToCards: onBack,
      );
    }
    return SelectingCardPhaseView(
      round: 'Round ${game.currentRound}',
      opposingPlayer: 'vs. $opponents',
      showChrome: !timesUp,
      showPrompt: _promptReveal && !timesUp,
      showChoice: !_promptReveal && !timesUp,
      showTimesUp: timesUp && elapsedAfterPick >= 500 && elapsedAfterPick < 4000,
      prompt: promptdPromptLabel(
        promptId: game.mine.promptId,
        matchIndex: matchIndex,
      ),
      timerValue: '$left',
      timerType: left <= 5 ? SDeckTimerType.alert : SDeckTimerType.default_,
      selectedIndex: _pose == 0 ? null : _selected,
      placedIndex: _pose == 4 ? _placedIndex : null,
      showLiftedCard: _pose >= 2 && _pose < 4 && !timesUp,
      liftedScale: _pose >= 3 ? 0.2 : 1,
      liftedRotation: _pose >= 3 ? -28.17 : -1.37,
      onPlacedCardTap: _pose == 3 && !timesUp ? _putBack : null,
      cards: [
        for (var i = 0; i < cards.length && i < tilts.length; i++)
          SDeckCardListEntry(
            imagePath: cards[i].imageUrl.contains('example.invalid')
                ? null
                : cards[i].imageUrl,
            rotationDegrees: tilts[i].rotationDegrees,
            onTap: !_promptReveal && left > 0
                ? () => _place(i, cards[i].imageUrl)
                : null,
          ),
      ],
    );
  }
}
