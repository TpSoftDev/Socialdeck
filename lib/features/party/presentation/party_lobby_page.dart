import 'dart:async';
import 'package:socialdeck/features/promptd/data/server_time_sync.dart';
import 'package:socialdeck/shared/session_save_guard.dart';
import 'package:socialdeck/features/promptd/data/game_preparation_repository.dart';
import 'package:socialdeck/features/promptd/presentation/promptd_play_page.dart';
import 'package:socialdeck/features/promptd/presentation/ready/ready_phase_view.dart';
import 'package:flutter/material.dart';
import 'package:socialdeck/features/games/providers/custom_party_preview.dart';
import 'package:socialdeck/features/games/presentation/pages/party_topics_examples_dialog.dart';
import 'package:socialdeck/features/games/presentation/pages/invite_sheet_page.dart';
import 'package:socialdeck/features/games/presentation/pages/party_lobby_binding.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:socialdeck/design_system/index.dart';
import 'package:socialdeck/shared/providers/auth_state_provider.dart';
import '../party.dart';
import '../providers/party_social_provider.dart';
import 'party_feedback.dart';
import 'party_settings_page.dart';
import 'package:socialdeck/features/profile/providers/profile_data_provider.dart';
import 'package:socialdeck/features/games/presentation/pages/prompt_setup_host_page.dart';
import 'package:socialdeck/features/games/presentation/pages/prompt_custom_setup_page.dart';
import 'package:socialdeck/features/games/providers/game_setup_provider.dart';
import 'package:socialdeck/config/routes/constants/route_constants.dart';
import 'package:socialdeck/features/decks/data/party_session_card_sync_service.dart';
import 'package:socialdeck/features/decks/domain/deck_entity.dart';
import 'package:socialdeck/features/decks/domain/decks_failure.dart';
import 'package:socialdeck/features/decks/domain/decks_repository.dart';
import 'package:socialdeck/features/decks/party_selection/party_pick_cards_sheet.dart';
import 'package:socialdeck/features/decks/providers/decks_actions_provider.dart';

/// Live Party screen. Back navigation never mutates membership.
class PartyLobbyPage extends ConsumerStatefulWidget {
  const PartyLobbyPage({super.key, required this.partyId});
  final String partyId;
  @override
  ConsumerState<PartyLobbyPage> createState() => _PartyLobbyPageState();
}

class _PartyLobbyPageState extends ConsumerState<PartyLobbyPage> {
  final seenEvents = <String>{};
  bool eventsInitialized = false;
  bool _startingGame = false;
  bool _rejoinedGame = false;
  bool _gameRouteOpen = false;
  bool _reportedPartyGone = false;
  bool _sessionMediaCleanupStarted = false;
  final feedback = ValueNotifier<PartyLobbyNotice?>(null);
  @override
  void initState() {
    super.initState();
    // Warm the shared clock while players are choosing cards and readying up.
    unawaited(ServerTimeSync.refresh());
  }

  @override
  void dispose() {
    feedback.dispose();
    super.dispose();
  }

  void _showToast({
    required SDeckToastStatus status,
    required String title,
    required String description,
  }) {
    feedback.value = PartyLobbyNotice(status, title, description);
  }

  Future<void> _startGameplay(String partyId) async {
    if (_startingGame) return;
    _rejoinedGame = true;
    setState(() => _startingGame = true);
    final repository = GamePreparationRepository();
    try {
      // Finish clock sampling before the server starts the five-second clock.
      await ServerTimeSync.refresh();
      if (!mounted) return;
      final result = await repository.call('startPromptdGame', partyId);
      final gameId = result['gameId'] as String?;
      if (!mounted || gameId == null || gameId.isEmpty) return;
      setState(() => _startingGame = false);
      await _openGameplay(gameId);
    } catch (error) {
      if (mounted) {
        _showToast(
          status: SDeckToastStatus.error,
          title: 'Could not start',
          description: error.toString(),
        );
      }
    } finally {
      repository.close();
      if (mounted) setState(() => _startingGame = false);
    }
  }

  Future<void> _openGameplay(String gameId) async {
    if (_gameRouteOpen) return;
    _gameRouteOpen = true;
    final action = await Navigator.of(context, rootNavigator: true).push<String>(
      PageRouteBuilder<String>(
        transitionDuration: SDeckMotionDuration.normal,
        reverseTransitionDuration: SDeckMotionDuration.normal,
        pageBuilder: (context, animation, secondaryAnimation) =>
            PromptdPlayPage(gameId: gameId),
        transitionsBuilder: (context, animation, secondaryAnimation, child) {
          return FadeTransition(
            opacity: CurvedAnimation(
              parent: animation,
              curve: SDeckMotionCurve.easeIn,
            ),
            child: child,
          );
        },
      ),
    );
    if (!mounted) return;
    _gameRouteOpen = false;
    setState(() => _rejoinedGame = false);
    if (action == 'replay') {
      await _startGameplay(widget.partyId);
    } else if (action == 'settings') {
      ref.invalidate(partyByIdProvider(widget.partyId));
      final party = await ref.read(partyByIdProvider(widget.partyId).future);
      if (mounted && party != null) await gameSettings(party, chooseGame: true);
    }
  }

  // A missing party is a toast, then Home. Not a custom screen.
  void _reportPartyGone(String message) {
    if (_reportedPartyGone) return;
    _reportedPartyGone = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      partyToast(context, message);
      if (GoRouter.maybeOf(context) != null) context.go('/home');
    });
  }

  Future<bool> command(Future<bool> Function(PartyActionsNotifier) run) async {
    final ok = await run(ref.read(partyActionsProvider.notifier));
    if (mounted && !ok) {
      _showToast(
        status: SDeckToastStatus.error,
        title: 'Party Error',
        description: partyErrorMessage(ref.read(partyActionsProvider).error),
      );
    }
    return ok;
  }

  @override
  Widget build(BuildContext context) {
    final uid = ref.watch(currentUserProvider)?.uid;
    if (uid == null) {
      return const Scaffold(body: Center(child: Text('Sign in to use Party.')));
    }
    final busy = ref.watch(partyActionsProvider).isLoading || _startingGame;
    final snapshot = ref.watch(partyByIdProvider(widget.partyId));
    ref.listen(partyEventsProvider(widget.partyId), (previous, next) {
      final events = next.asData?.value;
      if (events == null) return;
      for (final event in events.reversed) {
        if (seenEvents.add(event.id) && eventsInitialized) {
          feedback.value =
              event.type == 'promoted'
                  ? PartyLobbyNotice(
                    SDeckToastStatus.info,
                    'New Host',
                    '${event.name} will now lead the party.',
                  )
                  : PartyLobbyNotice(
                    SDeckToastStatus.note,
                    'Player Kicked',
                    '${event.name} is no longer in the party.',
                  );
        }
      }
      eventsInitialized = true;
    });
    return Scaffold(
      backgroundColor: context.semantic.surface,
      body: SafeArea(
        child: snapshot.when(
          skipLoadingOnRefresh: false,
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (e, _) {
            _reportPartyGone(partyErrorMessage(e));
            return const SizedBox.shrink();
          },
          data: (party) {
            if (party?.phase == PartyPhase.closed) {
              // A disbanded lobby goes straight Home; cleanup must not delay exit.
              WidgetsBinding.instance.addPostFrameCallback((_) {
                if (!mounted) return;
                context.go('/home');
                _cleanupSessionMediaIfNeeded(widget.partyId, uid);
              });
              return const SizedBox.shrink();
            }
            if (party == null || !party.members.containsKey(uid)) {
              WidgetsBinding.instance.addPostFrameCallback((_) {
                _cleanupSessionMediaIfNeeded(widget.partyId, uid);
              });
              _reportPartyGone(
                party == null
                    ? 'This party is no longer available.'
                    : 'You are no longer in this party.',
              );
              return const SizedBox.shrink();
            }
            // IA: Firebase is authoritative after restart and for other party members.
            final savedSetup = ref.watch(savedPartyAiSetupProvider(party.id));
            final saved = savedSetup.asData?.value;
            final preview =
                saved != null
                    ? (revision: saved.revision, draft: saved.draft)
                    : ref.watch(
                      customPartyPreviewsProvider,
                    )['$uid:${party.id}'];
            final host = party.hostId == uid;
            final lobby = party.phase == PartyPhase.lobby;
            // A later lobby (after the game) must be able to enter again.
            if (lobby && _rejoinedGame && !_startingGame) {
              _rejoinedGame = false;
            }
            final activeGameId = party.activeGameId;
            if (party.game?.id == 'promptd' &&
                party.phase == PartyPhase.playing &&
                !_rejoinedGame &&
                !_gameRouteOpen &&
                !_startingGame) {
              if (activeGameId != null && activeGameId.isNotEmpty) {
                _rejoinedGame = true;
                WidgetsBinding.instance.addPostFrameCallback((_) {
                  if (mounted) _openGameplay(activeGameId);
                });
              } else if (host) {
                // Older games started before activeGameId existed.
                _rejoinedGame = true;
                WidgetsBinding.instance.addPostFrameCallback((_) {
                  if (mounted) _startGameplay(party.id);
                });
              }
            }
            final me = party.members[uid]!;
            final ready = party.isReady(uid);
            if (host && ready && lobby && party.game?.id == 'promptd') {
              final readyCount =
                  party.members.keys.where(party.isReady).length;
              return Scaffold(
                backgroundColor: context.semantic.surface,
                body: SafeArea(
                  child: ReadyPhaseView(
                    readyCount: readyCount,
                    playerCount: party.members.length,
                    tutorialEnabled: party.tutorialEnabled,
                    onTutorialChanged: (enabled) {
                      command((actions) => actions.setTutorialEnabled(party.id, enabled));
                    },
                    onButtonPressed:
                        busy
                            ? null
                            : () => command(
                              (actions) => actions.setReady(party.id, false),
                            ),
                    onStart:
                        !busy && party.canStart
                            ? () {
                              if (party.game?.id == 'promptd') {
                                _startGameplay(party.id);
                              }
                            }
                            : null,
                  ),
                ),
              );
            }
            final handSnapshot = ref.watch(partyHandProvider(party.id));
            final hand = handSnapshot.asData?.value;
            final currentHand = hand?.revision == party.revision ? hand : null;
            // Restore the tile from this account's saved session catalog, not
            // ephemeral widget state that disappears when switching players.
            final decks = ref.watch(partyDecksProvider).asData?.value ?? const <PartyDeck>[];
            final deckIds = currentHand?.cards.map((card) => card.deckId).toSet() ?? <String>{};
            final savedDeck = decks.where((deck) => deckIds.contains(deck.id)).firstOrNull;
            final methodTitle = savedDeck == null
                ? null
                : savedDeck.name == 'Camera Roll' ? 'Camera Roll'
                : savedDeck.name == 'Free-to-Choose' || deckIds.length > 1
                    ? 'Free-to-Choose' : 'Single Deck';
            final methodDescription = switch (methodTitle) {
              'Single Deck' => 'Handpick 7 cards from one deck.',
              'Free-to-Choose' => 'Handpick all 7 cards yourself.',
              'Camera Roll' => 'Pick 7 photos from your phone.',
              _ => null,
            };
            final methodAsset = switch (methodTitle) {
              'Single Deck' => SDeckPartyAssets.singleDeckLarge,
              'Free-to-Choose' => SDeckPartyAssets.freeToChooseLarge,
              'Camera Roll' => SDeckPartyAssets.cameraRollLarge,
              _ => SDeckPartyAssets.pickSevenCards,
            };
            // The normal app and Live Party Dev now render the team's lobby.
            return InviteSheetPage(
              playMode: PartyPlayMode.normal,
              live: PartyLobbyBinding(
                code: party.id,
                feedback: feedback,
                seats: [
                  for (final member in party.members.values)
                    PartyLobbySeat(
                      member.uid,
                      member.name,
                      ready: party.isReady(member.uid),
                    ),
                ],
                isHost: host,
                gameSelected: party.game != null,
                busy: busy,
                ready: ready,
                playing: !lobby,
                onBack: () => context.go('/home'),
                onOptions: (leave) => liveOptions(party, uid, leave),
                onLeave: () => exitParty(party.id, uid),
                onDisband: () => exitParty(party.id, uid, disband: true),
                // Dialogs have their own route: watching only the lobby does not
                // refresh an already-open confirmation when the host changes.
                disbandGuard:
                    (builder) => Consumer(
                      builder: (_, dialogRef, _) {
                        final allowed =
                            _canActFromSnapshot(
                              dialogRef.watch(partyByIdProvider(party.id)),
                              dialogRef.watch(currentUserProvider)?.uid,
                              uid,
                              hostOnly: true,
                            ) &&
                            !dialogRef.watch(partyActionsProvider).isLoading;
                        return builder(allowed);
                      },
                    ),
                onPlayer: (id) {
                  final current =
                      ref.read(partyByIdProvider(party.id)).asData?.value;
                  final member = current?.members[id];
                  if (current != null && member != null) {
                    playerOptions(current, member, uid);
                  }
                },
                onInvite:
                    !busy && lobby && party.members.length < 8
                        ? (notify) => showModalBottomSheet<void>(
                          context: context,
                          isScrollControlled: true,
                          backgroundColor: Colors.transparent,
                          barrierColor: const Color.fromRGBO(31, 31, 31, 0.25),
                          builder:
                              (sheetContext) => PartyInviteSheet(
                                partyId: party.id,
                                onCodeCopied: () {
                                  _showToast(
                                    status: SDeckToastStatus.success,
                                    title: 'Copied',
                                    description: 'Party code copied.',
                                  );
                                },
                                onComplete: (notices) {
                                  Navigator.of(sheetContext).pop();
                                  for (final notice in notices) {
                                    notify(notice);
                                  }
                                },
                              ),
                        )
                        : null,
                // IA: Never show a summary from an older party settings revision.
                topicsStatus:
                    savedSetup.hasError
                        ? 'Could not load the saved AI setup.'
                        : savedSetup.isLoading && preview == null
                        ? 'Loading saved setup...'
                        : preview != null && preview.revision != party.revision
                        ? 'Settings changed. Ask the host to update and save prompts.'
                        : null,
                onRetryTopics:
                    savedSetup.hasError
                        ? () =>
                            ref.invalidate(savedPartyAiSetupProvider(party.id))
                        : null,
                onTopicsExamples:
                    preview != null &&
                            preview.revision == party.revision &&
                            party.game != null &&
                            lobby &&
                            !busy
                        ? () => showDialog<void>(
                          context: context,
                          builder:
                              (_) => PartyTopicsExamplesDialog(
                                draft: preview.draft,
                              ),
                        )
                        : null,
                onSettings:
                    host && lobby && !busy
                        ? () => gameSettings(party, chooseGame: true)
                        : null,
                onCards:
                    !busy && lobby
                        ? () => pickCards(party)
                        : null,
                cardsTitle:
                    currentHand == null || currentHand.cards.isEmpty
                        ? 'Pick 7 Cards'
                        : (methodTitle ?? 'Change Cards'),
                cardsDescription:
                    currentHand == null || currentHand.cards.isEmpty
                        ? 'Choose from one or many decks.'
                        : (methodDescription ??
                            '${currentHand.cards.length}/7 cards selected.'),
                cardsAsset:
                    currentHand == null || currentHand.cards.isEmpty
                        ? SDeckPartyAssets.pickSevenCards
                        : methodAsset,
                cardsStatus:
                    handSnapshot.hasError
                        ? SDeckOutlineButton(
                          text: 'Retry cards',
                          size: SDeckButtonSize.small,
                          fullWidth: true,
                          onPressed:
                              () => ref.invalidate(partyHandProvider(party.id)),
                        )
                        : null,
                onReady:
                    !busy &&
                            lobby &&
                            party.game != null &&
                            !handSnapshot.isLoading &&
                            !handSnapshot.hasError &&
                            (ready ||
                                me.cardCount == 7 &&
                                    me.selectionRevision == party.revision)
                        ? () => command((a) => a.setReady(party.id, !ready))
                        : null,
                onStart:
                    host && lobby && !busy && party.canStart
                        ? () {
                          if (party.game?.id == 'promptd') {
                            _startGameplay(party.id);
                          } else {
                            command((a) => a.startGame(party.id));
                          }
                        }
                        : null,
                showStart: party.game?.id != 'promptd',
              ),
            );
          },
        ),
      ),
    );
  }

  Future<void> liveOptions(Party party, String uid, VoidCallback leave) async {
    if (party.hostId != uid) {
      leave();
      return;
    }
    final action = await showModalBottomSheet<String>(
      context: context,
      builder:
          (ctx) => Consumer(
            builder: (ctx, sheetRef, _) {
              final snapshot = sheetRef.watch(partyByIdProvider(party.id));
              final viewer = sheetRef.watch(currentUserProvider)?.uid;
              final busy = sheetRef.watch(partyActionsProvider).isLoading;
              final active =
                  !busy && _canActFromSnapshot(snapshot, viewer, uid);
              final host = active && snapshot.asData?.value?.hostId == uid;
              return SingleChildScrollView(
                child: SDeckBottomSheet(
                  title: 'Your Options',
                  showCloseButton: false,
                  buttons: [
                    SDeckSolidButton(
                      text: 'Game Settings',
                      size: SDeckButtonSize.large,
                      iconLocation: SDeckButtonIconLocation.left,
                      icon: SDeckIcons(
                        SDeckIcon.settings,
                        size: SDeckSize.size24,
                        color: context.component.solidButtonIcon,
                      ),
                      fullWidth: true,
                      onPressed:
                          host &&
                                  snapshot.asData?.value?.phase ==
                                      PartyPhase.lobby
                              ? () => Navigator.pop(ctx, 'settings')
                              : null,
                    ),
                    SDeckOutlineButton(
                      text: 'Change Name',
                      size: SDeckButtonSize.large,
                      iconLocation: SDeckButtonIconLocation.left,
                      icon: SDeckIcons(
                        SDeckIcon.edit,
                        size: SDeckSize.size24,
                        color: context.component.outlineButtonIcon,
                      ),
                      fullWidth: true,
                      onPressed:
                          active ? () => Navigator.pop(ctx, 'name') : null,
                    ),
                    SDeckOutlineButton(
                      text: 'Leave',
                      size: SDeckButtonSize.large,
                      iconLocation: SDeckButtonIconLocation.left,
                      icon: SDeckIcons(
                        SDeckIcon.leave,
                        size: SDeckSize.size24,
                        color: context.semantic.error,
                      ),
                      fullWidth: true,
                      color: SDeckOutlineButtonColor.brightCoral,
                      onPressed:
                          active ? () => Navigator.pop(ctx, 'leave') : null,
                    ),
                  ],
                ),
              );
            },
          ),
    );
    if (!mounted || !_canStillAct(party.id, uid)) return;
    final current = ref.read(partyByIdProvider(party.id)).asData!.value!;
    if (action == 'settings') await gameSettings(current);
    if (action == 'leave') leave();
    if (action == 'name' && mounted) await renameInParty(party.id, uid);
  }

  Future<void> renameInParty(String partyId, String actorId) async {
    if (!mounted || !_canStillAct(partyId, actorId)) return;
    final member =
        ref.read(partyByIdProvider(partyId)).asData!.value!.members[actorId]!;
    // Reuse the exact Party Dev dialog; only the permission/data binding differs.
    final name = await showDialog<String>(
      context: context,
      barrierColor: const Color.fromRGBO(31, 31, 31, 0.25),
      builder:
          (dialogContext) => Consumer(
            builder:
                (_, dialogRef, _) => PartyChangeNameDialog(
                  initialName: member.name,
                  dialogContext: dialogContext,
                  maxLength: 24, // Current backend nickname limit.
                  enabled:
                      _canActFromSnapshot(
                        dialogRef.watch(partyByIdProvider(partyId)),
                        dialogRef.watch(currentUserProvider)?.uid,
                        actorId,
                      ) &&
                      !dialogRef.watch(partyActionsProvider).isLoading,
                ),
          ),
    );
    // A nickname belongs only to this membership, never to the account profile.
    if (!mounted || name == null || !_canStillAct(partyId, actorId)) return;
    final current =
        ref.read(partyByIdProvider(partyId)).asData!.value!.members[actorId]!;
    // Saving the same nickname needs no Firestore transaction or loading state.
    if (name == current.name) return;
    await command((a) => a.updateIdentity(partyId, name, current.characterId));
  }

  Future<bool> confirm(
    String title,
    String text,
    String action, {
    required SDeckThemedAsset visualAsset,
    BoxFit fit = BoxFit.contain,
    bool Function(WidgetRef)? canConfirm,
    String Function(WidgetRef)? liveDescription,
  }) async =>
      await showDialog<bool>(
        context: context,
        builder:
            (ctx) => Consumer(
              builder:
                  (context, ref, _) => Dialog(
                    backgroundColor: Colors.transparent,
                    insetPadding: const EdgeInsets.all(SDeckSpace.margin32),
                    child: SDeckDialog(
                      title: title,
                      description: liveDescription?.call(ref) ?? text,
                      content: SDeckVisualPlaceholder(
                        asset: visualAsset,
                        fit: fit,
                        borderRadius: BorderRadius.zero,
                      ),
                      showClose: false,
                      dialogWidth:
                          MediaQuery.sizeOf(context).width -
                          2 * SDeckSpace.margin32,
                      secondaryButtonText: 'Back',
                      onSecondaryPressed: () => Navigator.pop(ctx, false),
                      primaryAction: SDeckSolidButton(
                        text: action,
                        size: SDeckButtonSize.medium,
                        fullWidth: true,
                        color: SDeckSolidButtonColor.brightCoral,
                        onPressed:
                            canConfirm == null || canConfirm(ref)
                                ? () {
                                  // IA: A captured callback can outlive the enabled state.
                                  if (canConfirm == null || canConfirm(ref)) {
                                    Navigator.pop(ctx, true);
                                  }
                                }
                                : null,
                      ),
                    ),
                  ),
            ),
      ) ??
      false;

  // The team's UI owns confirmation; recheck permissions before writing.
  Future<void> exitParty(
    String partyId,
    String uid, {
    bool disband = false,
  }) async {
    if (!mounted ||
        ref.read(partyActionsProvider).isLoading ||
        !_canStillAct(partyId, uid, hostOnly: disband)) {
      return;
    }
    final ok = await command(
      (a) => disband ? a.disbandParty(partyId) : a.leaveParty(partyId),
    );
    if (!mounted) return;
    retryPartySession(ref);
    if (!ok) return;
    context.go('/home');
    await _cleanupSessionMediaIfNeeded(partyId, uid);
  }

  Future<void> _cleanupSessionMediaIfNeeded(String partyId, String uid) async {
    if (_sessionMediaCleanupStarted) return;
    _sessionMediaCleanupStarted = true;
    try {
      await PartySessionCardSyncService().cleanupSessionMedia(
        partyId: partyId,
        uid: uid,
      );
    } catch (_) {
      // Exit must still succeed if cleanup fails; orphaned media can retry later.
      _sessionMediaCleanupStarted = false;
    }
  }

  // Cached data is useful for display, but cannot authorize a pending action.
  bool _canActFromSnapshot(
    AsyncValue<Party?> snapshot,
    String? viewer,
    String uid, {
    bool hostOnly = false,
    bool lobbyOnly = false,
  }) {
    final party = snapshot.asData?.value;
    return !snapshot.isLoading &&
        !snapshot.hasError &&
        viewer == uid &&
        party != null &&
        party.phase != PartyPhase.closed &&
        party.members.containsKey(uid) &&
        (!hostOnly || party.hostId == uid) &&
        (!lobbyOnly || party.phase == PartyPhase.lobby);
  }

  bool _canStillAct(
    String id,
    String uid, {
    bool hostOnly = false,
    bool lobbyOnly = false,
  }) =>
      !ref.read(partyActionsProvider).isLoading &&
      _canActFromSnapshot(
        ref.read(partyByIdProvider(id)),
        ref.read(currentUserProvider)?.uid,
        uid,
        hostOnly: hostOnly,
        lobbyOnly: lobbyOnly,
      );

  bool _canManagePlayer(Party? party, String? uid, String target) =>
      party != null &&
      uid != null &&
      party.phase != PartyPhase.closed &&
      party.hostId == uid &&
      party.members.containsKey(uid) &&
      target != uid &&
      party.members.containsKey(target);

  bool _canStillManagePlayer(String partyId, String uid, String target) =>
      _canStillAct(partyId, uid, hostOnly: true) &&
      _canManagePlayer(
        ref.read(partyByIdProvider(partyId)).asData?.value,
        uid,
        target,
      );

  Future<void> playerOptions(
    Party party,
    PartyMember member,
    String uid,
  ) async {
    final action = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder:
          (ctx) => Consumer(
            builder: (context, sheetRef, _) {
              // Sheets live on a separate route, so subscribe to role changes here too.
              final snapshot = sheetRef.watch(partyByIdProvider(party.id));
              final current = snapshot.asData?.value;
              final viewer = sheetRef.watch(currentUserProvider)?.uid;
              final selected = current?.members[member.uid];
              final active =
                  !snapshot.isLoading &&
                  !snapshot.hasError &&
                  current != null &&
                  current.phase != PartyPhase.closed &&
                  current.members.containsKey(uid) &&
                  viewer == uid &&
                  selected != null;
              final busy = sheetRef.watch(partyActionsProvider).isLoading;
              // Keep the self card tied to the account username. Other-player cards
              // retain the requested frontend preview until Social is connected.
              final knownFriends =
                  sheetRef.watch(partyFriendsProvider).asData?.value ?? [];
              final matchingFriends = knownFriends.where(
                (f) => f.uid == member.uid,
              );
              final accountName =
                  member.uid == uid
                      ? sheetRef
                          .watch(profileDataProvider)
                          .asData
                          ?.value
                          .username
                      : matchingFriends.isEmpty
                      ? null
                      : matchingFriends.first.name;
              return SingleChildScrollView(
                child: SDeckProfileBottomSheet(
                  title: selected?.name ?? member.name,
                  avatar: SDeckProfileCardPlaceholder(
                    userId: member.uid,
                    variant: SDeckProfileCardVariant.fixed,
                    size: SDeckSize.size192,
                  ),
                  background: const SDeckVisualPlaceholder(
                    asset: SDeckPartyAssets.viewProfileVibrantYellow,
                    borderRadius: BorderRadius.zero,
                  ),
                  avatarIndicatorType: SDeckAvatarIndicatorType.textOnly,
                  avatarIndicatorText:
                      !active
                          ? 'Player unavailable'
                          : member.uid == uid
                          ? accountName ?? 'Player'
                          : 'Knows 3+',
                  // TODO(IA): 'Knows 3+' is the requested design placeholder, not a
                  // measured count. Replace it with Social data when available.
                  navLink: active && member.uid != uid,
                  navLinkTitle: 'View',
                  // TODO(party): Route to this member's Social profile once implemented
                  // (Figma Select Player Character 6059:6851: "Pressing this will allow
                  // the user to view this players profile.").
                  onNavLinkTap:
                      active && member.uid != uid
                          ? () => showDialog<void>(
                            context: ctx,
                            barrierColor: const Color.fromRGBO(31, 31, 31, 0.25),
                            builder:
                                (dialogContext) => Dialog(
                                  backgroundColor: Colors.transparent,
                                  insetPadding: const EdgeInsets.all(
                                    SDeckSpace.margin32,
                                  ),
                                  child: SDeckDialog(
                                    title: 'Profile Coming Soon',
                                    description:
                                        'Viewing player profiles is not connected yet.',
                                    showVisualPlaceholder: false,
                                    dialogWidth:
                                        MediaQuery.sizeOf(dialogContext).width -
                                        2 * SDeckSpace.margin32,
                                    primaryButtonText: 'OK',
                                    onPrimaryPressed:
                                        () => Navigator.pop(dialogContext),
                                    onClose: () => Navigator.pop(dialogContext),
                                  ),
                                ),
                          )
                          : null,
                  buttons: [
                    if (active && member.uid == uid)
                      SDeckSolidButton(
                        text: 'Change Name',
                        size: SDeckButtonSize.large,
                        iconLocation: SDeckButtonIconLocation.left,
                        icon: SDeckIcons(
                          SDeckIcon.edit,
                          size: SDeckSize.size24,
                          color: context.component.solidButtonIcon,
                        ),
                        fullWidth: true,
                        onPressed:
                            busy ? null : () => Navigator.pop(ctx, 'name'),
                      ),
                    if (active &&
                        _canManagePlayer(current, uid, member.uid)) ...[
                      SDeckSolidButton(
                        text: 'Promote to Host',
                        size: SDeckButtonSize.large,
                        iconLocation: SDeckButtonIconLocation.left,
                        icon: SDeckIcons(
                          SDeckIcon.crown,
                          size: SDeckSize.size24,
                          color: context.component.solidButtonIcon,
                        ),
                        fullWidth: true,
                        onPressed:
                            busy ? null : () => Navigator.pop(ctx, 'promote'),
                      ),
                      SDeckOutlineButton(
                        text: 'Kick',
                        size: SDeckButtonSize.large,
                        iconLocation: SDeckButtonIconLocation.left,
                        icon: SDeckIcons(
                          SDeckIcon.x,
                          size: SDeckSize.size24,
                          color: context.semantic.error,
                        ),
                        fullWidth: true,
                        color: SDeckOutlineButtonColor.brightCoral,
                        onPressed:
                            busy
                                ? null
                                : () async {
                                  // Keep the profile sheet underneath, as in Party Dev.
                                  final confirmed = await confirm(
                                    'Wait!',
                                    'Are you sure you want to kick ${member.name}?',
                                    'Kick',
                                    visualAsset: SDeckPartyAssets.kickPlayer,
                                    fit: BoxFit.cover,
                                    // IA: Explain a departure while this dialog is open;
                                    // do not leave a disabled Kick button without context.
                                    liveDescription: (dialogRef) {
                                      final latest = dialogRef.watch(
                                        partyByIdProvider(party.id),
                                      );
                                      if (!latest.isLoading &&
                                          !latest.hasError &&
                                          latest.asData?.value != null &&
                                          !latest.asData!.value!.members
                                              .containsKey(member.uid)) {
                                        return '${member.name} is no longer in this party.';
                                      }
                                      return 'Are you sure you want to kick ${member.name}?';
                                    },
                                    canConfirm:
                                        (dialogRef) =>
                                            _canActFromSnapshot(
                                              dialogRef.watch(
                                                partyByIdProvider(party.id),
                                              ),
                                              dialogRef
                                                  .watch(currentUserProvider)
                                                  ?.uid,
                                              uid,
                                              hostOnly: true,
                                            ) &&
                                            !dialogRef
                                                .watch(partyActionsProvider)
                                                .isLoading &&
                                            _canManagePlayer(
                                              dialogRef
                                                  .watch(
                                                    partyByIdProvider(party.id),
                                                  )
                                                  .asData
                                                  ?.value,
                                              uid,
                                              member.uid,
                                            ),
                                  );
                                  if (ctx.mounted &&
                                      confirmed &&
                                      _canStillManagePlayer(
                                        party.id,
                                        uid,
                                        member.uid,
                                      )) {
                                    Navigator.pop(ctx, 'kick');
                                  }
                                },
                      ),
                    ],
                  ],
                ),
              );
            },
          ),
    );
    if (!mounted) return;
    if (action == 'name' && mounted) {
      if (member.uid == uid) await renameInParty(party.id, uid);
    } else if (action == 'promote') {
      if (!_canStillManagePlayer(party.id, uid, member.uid)) return;
      await command((a) => a.promoteHost(party.id, member.uid));
    } else if (action == 'kick') {
      if (!_canStillManagePlayer(party.id, uid, member.uid)) return;
      // Recheck after the dialog; a captured callback may outlive host rights.
      if (mounted && _canStillManagePlayer(party.id, uid, member.uid)) {
        await command((a) => a.kickPlayer(party.id, member.uid));
      }
    }
  }

  Future<void> gameSettings(Party party, {bool chooseGame = false}) async {
    final uid = ref.read(currentUserProvider)?.uid;
    if (uid == null ||
        !_canStillAct(party.id, uid, hostOnly: true, lobbyOnly: true)) {
      return;
    }
    // IA: The logo always opens Game Library, even after a game was selected.
    // The options-menu settings action still edits the current game directly.
    if (chooseGame || party.game == null) {
      await Navigator.of(context).push<void>(
        MaterialPageRoute(
          builder:
              (libraryContext) => PromptSetupHostPage(
                live: true,
                onBack: () => Navigator.pop(libraryContext),
                onCustom: () async {
                  // IA: Host rights may change while the options sheet is open.
                  if (!mounted ||
                      !libraryContext.mounted ||
                      !_canStillAct(
                        party.id,
                        uid,
                        hostOnly: true,
                        lobbyOnly: true,
                      )) {
                    return;
                  }
                  // IA: Capture the normal party target before opening Custom AI.
                  ref.read(customSetupTargetProvider.notifier).state = (
                    uid: uid,
                    partyId: party.id,
                    revision:
                        ref
                            .read(partyByIdProvider(party.id))
                            .asData!
                            .value!
                            .revision,
                  );
                  final setup = ref.read(gameSetupProvider.notifier);
                  await setup.resetDomain();
                  await setup.updateGame("Prompt'd");
                  await setup.updateAIUse(true);
                  if (!mounted ||
                      !libraryContext.mounted ||
                      !_canStillAct(
                        party.id,
                        uid,
                        hostOnly: true,
                        lobbyOnly: true,
                      )) {
                    return;
                  }
                  // IA: Push above the library so Back returns there, not to the sheet.
                  // This opens setup only; the real AI backend is connected separately.
                  await Navigator.of(libraryContext).push<void>(
                    MaterialPageRoute(
                      builder: (_) => const PromptCustomSetupPage(),
                    ),
                  );
                },
                onNormal: () async {
                  // Recheck after the library was open; no captured host permissions.
                  if (!mounted ||
                      !libraryContext.mounted ||
                      !_canStillAct(
                        party.id,
                        uid,
                        hostOnly: true,
                        lobbyOnly: true,
                      )) {
                    return;
                  }
                  final current =
                      ref.read(partyByIdProvider(party.id)).asData!.value!;
                  final saved = await Navigator.of(libraryContext).push<bool>(
                    MaterialPageRoute<bool>(
                      builder:
                          (_) =>
                              PartySettingsPage(party: current, actorId: uid),
                    ),
                  );
                  // A confirmed write must not wait for the snapshot listener.
                  // Cancel returns null, so it keeps the Game Library open.
                  if (mounted && libraryContext.mounted && saved == true) {
                    Navigator.pop(libraryContext);
                  }
                },
              ),
        ),
      );
    } else {
      await Navigator.of(context).push<bool>(
        MaterialPageRoute<bool>(
          builder: (_) => PartySettingsPage(party: party, actorId: uid),
        ),
      );
    }
  }

  Future<void> pickCards(Party party) async {
    final uid = ref.read(currentUserProvider)?.uid;
    if (uid == null || !_canStillAct(party.id, uid, lobbyOnly: true)) return;

    if (party.game == null) {
      _showToast(
        status: SDeckToastStatus.info,
        title: party.hostId == uid ? 'Select a game first' : 'Waiting for the host',
        description: party.hostId == uid
            ? 'Select a game before choosing cards.'
            : 'Wait for the host to select a game before choosing cards.',
      );
      return;
    }

    final hand = ref.read(partyHandProvider(party.id)).valueOrNull;
    final hasHand = hand != null && hand.cards.isNotEmpty;
    final method = await showPartyPickCardsSheet(
      context: context,
      hasHand: hasHand,
    );
    if (!mounted || method == null) return;

    switch (method) {
      case PartyPickCardsMethod.freeToChoose:
        final drafts = await context.push<List<NewDeckCardDraft>>(
          AppPaths.partyFreeToChoose,
        );
        if (!mounted || drafts == null || drafts.isEmpty) return;
        if (drafts.length != 7) {
          _showToast(
            status: SDeckToastStatus.warning,
            title: 'Pick 7 Cards',
            description: 'Pick exactly 7 photos to continue.',
          );
          return;
        }
        final freeOk = await _uploadDraftsAndSelect(
          party: party,
          uid: uid,
          drafts: drafts,
          catalogDeckName: 'Free-to-Choose',
        );
        if (!mounted || !freeOk) return;
        return;
      case PartyPickCardsMethod.singleDeck:
        final deck = await context.push<DeckEntity>(AppPaths.partyPickDeck);
        if (!mounted || deck == null) return;
        final drafts = await context.push<List<NewDeckCardDraft>>(
          AppPaths.partyPickDeckCards,
          extra: deck,
        );
        if (!mounted || drafts == null || drafts.isEmpty) return;
        if (drafts.length != 7) {
          _showToast(
            status: SDeckToastStatus.warning,
            title: 'Pick 7 Cards',
            description: 'Pick exactly 7 photos to continue.',
          );
          return;
        }
        final singleOk = await _uploadDraftsAndSelect(
          party: party,
          uid: uid,
          drafts: drafts,
          catalogDeckName: deck.name,
        );
        if (!mounted || !singleOk) return;
        return;
      case PartyPickCardsMethod.cameraRoll:
        final drafts = await context.push<List<NewDeckCardDraft>>(
          AppPaths.cameraRoll,
          extra: 7,
        );
        if (!mounted || drafts == null || drafts.isEmpty) return;
        if (drafts.length != 7) {
          _showToast(
            status: SDeckToastStatus.warning,
            title: 'Pick 7 Cards',
            description: 'Pick exactly 7 photos to continue.',
          );
          return;
        }
        final cameraOk = await _uploadDraftsAndSelect(
          party: party,
          uid: uid,
          drafts: drafts,
          catalogDeckName: 'Camera Roll',
        );
        if (!mounted || !cameraOk) return;

    }
  }

  Future<bool> _uploadDraftsAndSelect({
    required Party party,
    required String uid,
    required List<NewDeckCardDraft> drafts,
    required String catalogDeckName,
  }) => SessionSaveGuard.instance.run(() => _savePartyHand(
    party: party, uid: uid, drafts: drafts, catalogDeckName: catalogDeckName,
  ));

  Future<bool> _savePartyHand({
    required Party party,
    required String uid,
    required List<NewDeckCardDraft> drafts,
    required String catalogDeckName,
  }) async {
    _showToast(
      status: SDeckToastStatus.info,
      title: 'Uploading',
      description: 'Uploading your 7 cards…',
    );
    try {
      final cardIds = await PartySessionCardSyncService().syncCameraRollHand(
        partyId: party.id,
        uid: uid,
        drafts: drafts,
        catalogDeckName: catalogDeckName,
      );
      if (!mounted) return false;
      final ok = await command(
        (actions) => actions.selectCards(party.id, cardIds),
      );
      if (!mounted || !ok) return false;
      _showToast(
        status: SDeckToastStatus.success,
        title: 'Cards Ready',
        description: '7/7 cards ready.',
      );
      return true;
    } on DecksFailure catch (error) {
      if (!mounted) return false;
      _showToast(
        status: SDeckToastStatus.error,
        title: decksErrorTitle(error.code),
        description: decksErrorMessage(error.code),
      );
      return false;
    }
  }

}

/// Multi-recipient results are independent: one failure cannot hide successes.
class PartyInviteSheet extends ConsumerStatefulWidget {
  const PartyInviteSheet({
    super.key,
    required this.partyId,
    this.onCodeCopied,
    this.onComplete,
  });
  final VoidCallback? onCodeCopied;
  final ValueChanged<List<PartyInviteNotice>>? onComplete;
  final String partyId;
  @override
  ConsumerState<PartyInviteSheet> createState() => _PartyInviteSheetState();
}

class _PartyInviteSheetState extends ConsumerState<PartyInviteSheet> {
  final selected = <String>{};
  bool busy = false;

  @override
  Widget build(BuildContext context) {
    ref.listen(partyFriendsProvider, (previous, next) {
      final items = next.asData?.value;
      if (items == null) return;
      final ids = items.map((friend) => friend.uid).toSet();
      if (selected.any((id) => !ids.contains(id))) {
        setState(() => selected.retainAll(ids));
      }
    });
    final friends = ref.watch(partyFriendsProvider);
    return Material(
      color: context.semantic.surface,
      child: SingleChildScrollView(
        child: friends.when(
          loading:
              () => const Padding(
                padding: EdgeInsets.all(32),
                child: Center(child: CircularProgressIndicator()),
              ),
          error:
              (error, _) => Padding(
                padding: const EdgeInsets.all(24),
                child: SDeckOutlineButton(
                  text: 'Retry friends',
                  onPressed: () => ref.invalidate(partyFriendsProvider),
                ),
              ),
          data:
              (items) => Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (items.isEmpty)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(
                        SDeckSpace.padding16,
                        SDeckSpace.padding16,
                        SDeckSpace.padding16,
                        0,
                      ),
                      child: Text(
                        'No friends available. Share your party code to invite players.',
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.caption.copyWith(
                          color: context.semantic.secondary,
                        ),
                      ),
                    ),
                  // The same friend sheet used in Game Dev, with UIDs instead of names
                  // as selection keys so two friends may safely share a display name.
                  SDeckFriendSheet(
                    gameCode: widget.partyId,
                    friends: [
                      for (final friend in items)
                        SDeckFriendSheetEntry(
                          id: friend.uid,
                          username: friend.name,
                          indicatorText: friend.online ? 'Online' : null,
                        ),
                    ],
                    selectedIds: selected,
                    enabled: !busy,
                    onSelectionChanged:
                        (id) => setState(() {
                          if (!selected.remove(id)) selected.add(id);
                        }),
                    onInvite: (_) => send(),
                    onCopyCode: () async {
                      await Clipboard.setData(
                        ClipboardData(text: widget.partyId),
                      );
                      widget.onCodeCopied?.call();
                    },
                  ),
                ],
              ),
        ),
      ),
    );
  }

  Future<void> send() async {
    // IA: A retained button callback must not read context after disposal.
    if (!mounted) return;
    // IA: A popped sheet stays mounted during its closing animation. Capture
    // its route so a completed request cannot start the next send after dismissal.
    // Already submitted Firebase work cannot be recalled by closing the UI.
    final route = ModalRoute.of(context);
    bool canContinue() => mounted && (route?.isActive ?? true);
    // A second callback can arrive before Flutter rebuilds the disabled button.
    if (!canContinue() || busy || selected.isEmpty) return;
    final repository = ref.read(partyRepositoryProvider);
    // Recheck the current list even for callbacks captured before a rebuild.
    final friends = ref.read(partyFriendsProvider);
    if (friends.isLoading || friends.hasError) return;
    // Resolve selected recipients once; keep the per-send availability recheck.
    final namesById = {
      for (final friend in friends.asData?.value ?? <PartyFriend>[])
        friend.uid: friend.name,
    };
    final targets = selected.where(namesById.containsKey).toList();
    if (targets.isEmpty) return;
    setState(() {
      busy = true;
    });
    final notices = <PartyInviteNotice>[];
    final sentNames = <String>[];
    for (final uid in targets) {
      if (!canContinue())
        break; // Closing the sheet cancels recipients not yet sent.
      // A friend may disappear while an earlier recipient is being sent.
      final currentFriends = ref.read(partyFriendsProvider);
      if (currentFriends.isLoading || currentFriends.hasError) {
        notices.add(
          const PartyInviteNotice(
            success: false,
            description:
                'Friends could not be refreshed. Reopen the invite sheet and retry.',
          ),
        );
        break;
      }
      if (!(currentFriends.asData?.value.any((f) => f.uid == uid) ?? false)) {
        notices.add(
          const PartyInviteNotice(
            success: false,
            description: 'A selected friend is no longer available.',
          ),
        );
        continue;
      }
      try {
        await repository.invitePlayer(widget.partyId, uid);
        if (canContinue()) {
          setState(() {
            sentNames.add(namesById[uid]!);
            selected.remove(uid);
          });
        }
      } catch (error) {
        // IA: Loss of membership/auth or a closed party invalidates the rest
        // of the batch. Keep prior successes, but do not send more doomed calls.
        final stopBatch =
            error is PartyFailure &&
            const {
              PartyError.forbidden,
              PartyError.closed,
              PartyError.unauthenticated,
              PartyError.permissionDenied,
            }.contains(error.code);
        if (canContinue()) {
          final name = namesById[uid]!;
          notices.add(
            PartyInviteNotice(
              success: false,
              description:
                  error is PartyFailure &&
                          error.code == PartyError.alreadyInParty
                      ? '$name is already in the party.'
                      : '$name: ${partyErrorMessage(error)}${stopBatch ? ' Remaining invitations were not sent.' : ''}',
            ),
          );
        }
        if (stopBatch) break;
      }
    }
    if (!canContinue()) return;
    // Match Party Dev: errors first, then one success toast for the batch.
    // Do not add anyone to the roster; they must accept in Social.
    if (sentNames.isNotEmpty) {
      // IA: For mixed results name the successful recipients, so a success
      // toast cannot be mistaken for confirmation that the whole batch worked.
      notices.add(
        PartyInviteNotice(
          success: true,
          description:
              notices.isEmpty
                  ? 'It will be in their inbox in the Social tab.'
                  : 'Sent to ${sentNames.join(', ')}. It will be in their Social inbox.',
        ),
      );
    }
    setState(() => busy = false);
    widget.onComplete?.call(notices);
  }
}

/// Resolve legacy Return to Game links from the signed-in user's session.
class PartySessionPage extends ConsumerWidget {
  const PartySessionPage({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) => ref
      .watch(activePartyProvider)
      .when(
        loading:
            () => const Scaffold(
              body: Center(child: CircularProgressIndicator()),
            ),
        error: (error, _) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (context.mounted) partyToast(context, partyErrorMessage(error));
          });
          return Scaffold(
            body: Center(
              child: SDeckOutlineButton(
                text: 'Retry',
                onPressed: () => retryPartySession(ref),
              ),
            ),
          );
        },
        data:
            (party) =>
                party != null && party.phase != PartyPhase.closed
                    ? PartyLobbyPage(partyId: party.id)
                    : Builder(
                      builder: (context) {
                        WidgetsBinding.instance.addPostFrameCallback((_) {
                          if (context.mounted) {
                            partyToast(context, 'You are not in a party.');
                          }
                        });
                        return const SizedBox.shrink();
                      },
                    ),
      );
}
