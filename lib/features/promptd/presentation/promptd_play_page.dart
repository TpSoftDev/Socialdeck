/*------------------------- promptd_play_page.dart --------------------------*/
// The screen opened after Start. It watches the emulator game and shows
// the introduction, the round introduction, then the hand or waiting.
// Pressing a card uses the Selecting Card screen: blue, lifted, then
// down on the image. The existing Waiting screen opens after that beat.
// A slot that is already filled opens on Waiting. The backend supplies
// the round, the opponent, the clock, and the saved pick.
// A vote tap sends this phone's ballot. The server stores that ballot.
// The finalized pair document is written when the round closes.
//
// Usage:
//   PromptdPlayPage(gameId: gameId)
/*--------------------------------------------------------------------------*/

//-------------------------------- Imports --------------------------------//
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:socialdeck/design_system/index.dart';
import 'package:socialdeck/features/decks/providers/decks_providers.dart';
import 'package:socialdeck/features/party/domain/party_models.dart';
import 'package:socialdeck/features/party/providers/party_providers.dart';
import 'package:socialdeck/features/promptd/domain/promptd_ballot.dart';
import 'package:socialdeck/features/promptd/domain/promptd_vote_handoff.dart';
import 'package:socialdeck/features/promptd/presentation/announcement/promptd_announcement_view.dart';
import 'package:socialdeck/features/promptd/presentation/introduction/introduction_phase_view.dart';
import 'package:socialdeck/features/promptd/presentation/introduction/introduction_tutorial_phase_view.dart';
import 'package:socialdeck/features/promptd/presentation/promptd_round_flow_page.dart';
import 'package:socialdeck/features/promptd/presentation/round/round_introduction_phase_view.dart';
import 'package:socialdeck/features/promptd/presentation/round/selecting_card_phase_view.dart';
import 'package:socialdeck/features/promptd/presentation/round/waiting_free_phase_view.dart';
import 'package:socialdeck/features/promptd/presentation/round/waiting_plus_phase_view.dart';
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
  int _intro = 0;
  int _round = 0;
  int _voteMatchIndex = 0;
  int? _voteRound;
  int? _shownRound;
  int? _closeRequestedRound;
  int? _pickOpenedRound;
  String? _voteCloseMatch;
  bool _checkedReopen = false;
  bool _followedTutorial = false;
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

  @override
  void initState() {
    super.initState();
    _advanceIntro();
    _clock = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _hold?.cancel();
    _clock?.cancel();
    super.dispose();
  }

  // The introduction screen's own frames: blank, presents, artwork.
  void _advanceIntro() {
    _hold?.cancel();
    _hold = Timer(SDeckMotionDuration.pause + SDeckMotionDuration.normal, () {
      if (!mounted || _place != 0) return;
      if (_intro >= 2) {
        setState(() => _place = 1);
        _advanceRound();
        return;
      }
      setState(() => _intro++);
      _advanceIntro();
    });
  }

  // The round introduction's own frames: blank, the round, blank, opponent.
  void _advanceRound() {
    _hold?.cancel();
    _hold = Timer(SDeckMotionDuration.pause + SDeckMotionDuration.normal, () {
      if (!mounted || _place != 1) return;
      if (_round >= 3) {
        setState(() => _place = 2);
        return;
      }
      setState(() => _round++);
      _advanceRound();
    });
  }

  int _handSeconds(PromptdGameState? game) {
    final ends = game?.pickEndsAt;
    if (ends == null) return 20;
    return _secondsLeft(ends);
  }

  int _secondsLeft(DateTime ends) {
    final seconds = ends.difference(DateTime.now()).inSeconds;
    if (seconds < 0) return 0;
    if (seconds > 20) return 20;
    return seconds;
  }

  @override
  Widget build(BuildContext context) {
    final game = ref.watch(promptdGameProvider(widget.gameId)).asData?.value;
    final uid = ref.watch(currentUserProvider)?.uid;

    if (game != null && game.phase == 'tutorial') {
      _followedTutorial = true;
      _hold?.cancel();
      final ends = game.tutorialEndsAt;
      if (ends != null && DateTime.now().isAfter(ends) && !_tutorialClosed) {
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
    if (_followedTutorial &&
        game != null &&
        game.phase == 'picking' &&
        _place < 1) {
      _followedTutorial = false;
      _place = 1;
      _advanceRound();
    }

    if (game != null && game.phase == 'final-two') {
      return Scaffold(
        backgroundColor: context.semantic.surface,
        body: const SafeArea(
          child: PromptdAnnouncementView(
            title: 'Final Two!',
            message: 'Vote for the best card of the tournament.',
          ),
        ),
      );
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

    if (game != null && game.phase == 'voting' && game.payload.isNotEmpty) {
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
      if (voteSeconds == 0 &&
          game.currentVoteMatchId != null &&
          game.displays[game.currentVoteMatchId] == null &&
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
        scenario: scenario,
        results: emptyPromptdResults,
        currentPlayerId: uid,
        secondsLeft: voteSeconds,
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
        onRoundFinished: () {
          if (index + 1 < game.payload.length) {
            setState(() => _voteMatchIndex = index + 1);
          } else {
            Navigator.of(context).maybePop();
          }
        },
      );
    }

    if (game != null && game.phase != 'voting') {
      _voteMatchIndex = 0;
      _voteRound = null;
      if (!_checkedReopen && uid != null) {
        _checkedReopen = true;
        final placed = game.mine.slots
            .where((slot) => slot.playerId == uid)
            .map((slot) => slot.imagePath)
            .firstOrNull;
        final left = game.pickEndsAt == null
            ? null
            : _secondsLeft(game.pickEndsAt!);
        if ((placed != null && placed.isNotEmpty) ||
            (left != null && left < 15)) {
          _hold?.cancel();
          _place = 2;
        }
      }
      if (game.phase == 'picking' &&
          game.pickEndsAt != null &&
          DateTime.now().isAfter(game.pickEndsAt!) &&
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
        showPresents: _intro >= 1,
        showArtwork: _intro >= 2,
      ),
      1 => RoundIntroductionPhaseView(
        showRound: _round == 1,
        showOpponent: _round == 3,
        roundTitle: 'Round ${game?.currentRound ?? 1}',
        roundBody: _roundBody(game?.currentRound ?? 1, game?.roundAmount),
        opponentName: (game?.currentRound ?? 1) >= 3
            ? 'Everyone'
            : _opponents(game, uid),
        showOpponentProfile: (game?.currentRound ?? 1) < 3,
      ),
      _ => _PickOrWait(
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
      // The card hand is on screen. The announcement does not start the 20s.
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

  String _opponents(PromptdGameState? game, String? uid) {
    if (game == null || uid == null) return '';
    final party = ref.watch(partyByIdProvider(game.partyId)).asData?.value;
    return game.mine.slots
        .where((slot) => slot.playerId != uid)
        .map((slot) => party?.members[slot.playerId]?.name ?? slot.playerName)
        .join(' and ');
  }

  Widget _tutorialView(PromptdGameState game, String? uid) {
    final started = game.tutorialStartedAt ?? DateTime.now();
    final elapsed = DateTime.now().difference(started);
    final intro = elapsed < const Duration(seconds: 4);
    final intoTutorial = elapsed - const Duration(seconds: 4);
    final progress = intro
        ? 0.0
        : (intoTutorial.inMilliseconds / 40000).clamp(0.0, 1.0);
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
        ? 40
        : (40 - intoTutorial.inSeconds).clamp(0, 40);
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
  bool _waiting = false;
  Timer? _hold;

  bool _promptReveal = true;

  @override
  void initState() {
    super.initState();
    if (widget.secondsLeft < 15) {
      _promptReveal = false;
      return;
    }
    Future<void>.delayed(const Duration(milliseconds: 1600), () {
      if (mounted) setState(() => _promptReveal = false);
    });
  }

  @override
  void dispose() {
    _hold?.cancel();
    super.dispose();
  }

  // A filled slot opens on Waiting, including after a network reconnect.
  void _sync(String? placed, List<PartyCard> cards) {
    if (placed == null || placed.isEmpty) return;
    if (_waiting || _pose != 0) return;
    _waiting = true;
    _pose = 3;
    final index = cards.indexWhere((card) => card.imageUrl == placed);
    if (index >= 0) _selected = index;
  }

  void _write(String? imagePath) {
    ref.read(promptdGameActionsProvider).writePick(widget.gameId, imagePath);
  }

  void _place(int index, String imageUrl) {
    if (_waiting || widget.secondsLeft == 0) return;
    if (_pose != 0 && _pose != 4) return;
    setState(() {
      _selected = index;
      _placedIndex = null;
      _pose = 1;
    });
    _advancePose(imageUrl);
  }

  // The pick is saved when the card lands. Waiting opens on the next beat,
  // which is the existing Waiting screen, not a new one.
  void _advancePose(String imageUrl) {
    _hold?.cancel();
    _hold = Timer(SDeckMotionDuration.pause + SDeckMotionDuration.normal, () {
      if (!mounted || _waiting) return;
      if (_pose < 3) {
        setState(() => _pose++);
        if (_pose == 3) _write(imageUrl);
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
    if (_waiting) {
      final plus = ref.watch(isSocialdeckPlusProvider).asData?.value ?? false;
      final roundLabel = 'Round ${game.currentRound}';
      final versus = 'vs. $opponents';
      final timerType = left <= 5
          ? SDeckTimerType.alert
          : SDeckTimerType.enlarged;
      if (plus) {
        return WaitingPlusPhaseView(
          showChrome: true,
          showWait: left > 0,
          showTimesUp: left == 0,
          round: roundLabel,
          opposingPlayer: versus,
          timerValue: '$left',
          timerType: timerType,
        );
      }
      return WaitingFreePhaseView(
        showChrome: true,
        showWait: left > 0,
        showTimesUp: left == 0,
        round: roundLabel,
        opposingPlayer: versus,
        timerValue: '$left',
        timerType: timerType,
      );
    }
    final bool timesUp = left == 0 && _pose != 1 && _pose != 2 && _pose != 3;
    final tilts = SDeckCardListSheet.designCards;
    final matchIndex = game.payload.indexWhere(
      (match) => match.slots.any((slot) => slot.playerId == uid),
    );
    return SelectingCardPhaseView(
      showChrome: !timesUp,
      showPrompt: _promptReveal && !timesUp,
      showChoice: !_promptReveal && !timesUp,
      showTimesUp: timesUp,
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
            onTap: (_pose == 0 || _pose == 4) && left > 0
                ? () => _place(i, cards[i].imageUrl)
                : null,
          ),
      ],
    );
  }
}
