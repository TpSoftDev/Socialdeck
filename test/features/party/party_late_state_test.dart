import 'dart:async';
import 'package:socialdeck/features/games/data/mock_game_setup_repository.dart';
import 'package:socialdeck/features/games/providers/game_setup_provider.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:socialdeck/design_system/index.dart';
import 'package:socialdeck/features/party/party.dart';
import 'package:socialdeck/features/party/presentation/party_lobby_page.dart';
import 'package:socialdeck/features/party/presentation/party_home_controls.dart';
import 'package:socialdeck/shared/providers/auth_state_provider.dart';
import 'firebase_party_repository_test.dart' show TestUser;
import 'party_wiring_test.dart' as fixtures;

class LateStateRepository extends fixtures.UiRepository {
  final leaves = <String>[];
  final disbands = <String>[];
  final games = <PartyGame?>[];
  @override
  Future<void> leaveParty(String id) async => leaves.add(id);
  @override
  Future<void> disbandParty(String id) async => disbands.add(id);
  @override
  Future<void> selectGame(
    String id,
    PartyGame? game, {
    int? expectedRevision,
  }) async => games.add(game);
}

Future<ProviderContainer> mount(
  WidgetTester tester,
  LateStateRepository repo,
  StreamController<Party?> updates, {
  Party? initial,
  Stream<List<PartyDeck>>? decks,
  List<RouteBase> extraRoutes = const [],
}) async {
  final router = GoRouter(
    initialLocation: '/party',
    routes: [
      ...extraRoutes,
      GoRoute(path: '/home', builder: (_, __) => const Text('Home')),
      // IA: Verify Party hands off without implementing the Decks feature.
      GoRoute(path: '/decks', builder: (_, __) => const Text('Teammate Decks route')),
      GoRoute(
        path: '/party',
        builder: (_, __) => const PartyLobbyPage(partyId: '123456'),
      ),
    ],
  );
  addTearDown(router.dispose);
  final container = ProviderContainer(
    overrides: [
      // IA: Exercise draft isolation without constructing a live AI client.
      gameSetupProvider.overrideWith(
        (ref) => GameSetupNotifier(MockGameSetupRepository()),
      ),
      currentUserProvider.overrideWithValue(TestUser('host')),
      partyRepositoryProvider.overrideWithValue(repo),
      partyByIdProvider('123456').overrideWith((ref) => updates.stream),
      partyHandProvider('123456').overrideWith((ref) => Stream.value(null)),
      partyEventsProvider('123456').overrideWith((ref) => Stream.value([])),
      partyDecksProvider.overrideWith(
        (ref) =>
            decks ??
            Stream.value([const PartyDeck(id: 'deck', name: 'My Deck')]),
      ),
      partyAllCardsProvider.overrideWith(
        (ref) => Stream.value(fixtures.cards(7)),
      ),
    ],
  );
  addTearDown(container.dispose);
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: MaterialApp.router(
        theme: SDeckAppTheme.light,
        routerConfig: router,
      ),
    ),
  );
  updates.add(initial ?? fixtures.lobby());
  await tester.pumpAndSettle();
  return container;
}

void main() {
  for (final joining in [true, false]) {
    testWidgets(
      '${joining ? "Join" : "Create"} refuses a retained failed session',
      (tester) async {
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              currentUserProvider.overrideWithValue(TestUser('host')),
              partyRepositoryProvider.overrideWithValue(LateStateRepository()),
              partyInvitationsProvider.overrideWith((ref) => Stream.value([])),
              activePartyProvider.overrideWith(
                (ref) => AsyncError<Party?>(
                  const PartyFailure(PartyError.network),
                  StackTrace.current,
                ).copyWithPrevious(AsyncData(fixtures.lobby())),
              ),
            ],
            child: MaterialApp(
              theme: SDeckAppTheme.light,
              home: const Scaffold(
                body: SingleChildScrollView(child: PartyHomeControls()),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.text(joining ? 'Join a Party' : 'Create Party'));
        await tester.pumpAndSettle();
        expect(find.byType(TextField), findsNothing);
        expect(find.byType(AlertDialog), findsNothing);
        expect(find.text('Retry party connection'), findsOneWidget);
      },
    );
  }
  testWidgets('Leave stays a leave when the roster changes during confirmation', (
    tester,
  ) async {
    final updates = StreamController<Party?>();
    addTearDown(updates.close);
    final repo = LateStateRepository();
    final solo = fixtures.lobby().copyWith(
      members: {'host': fixtures.lobby().members['host']!},
    );
    await mount(tester, repo, updates);
    await tester.tap(find.byKey(const ValueKey('party-options')));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Leave'));
    await tester.tap(find.text('Leave'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Leave Party'));
    await tester.pumpAndSettle();
    updates.add(solo);
    await tester.pumpAndSettle();
    // The intent is leave; the repository decides succession from the live roster.
    expect(find.widgetWithText(SDeckSolidButton, 'Leave'), findsOneWidget);
    await tester.tap(find.widgetWithText(SDeckSolidButton, 'Leave'));
    await tester.pumpAndSettle();
    expect(repo.leaves, ['123456']);
    expect(repo.disbands, isEmpty);
    expect(find.text('Home'), findsOneWidget);
  });

  for (final change in ['host', 'removed', 'closed', 'error']) {
    testWidgets(
      'pending disband blocks $change changes, including stale callback',
      (tester) async {
        final updates = StreamController<Party?>();
        addTearDown(updates.close);
        final repo = LateStateRepository();
        await mount(tester, repo, updates);
        await tester.tap(find.byKey(const ValueKey('party-options')));
        await tester.pumpAndSettle();
        await tester.ensureVisible(find.text('Leave'));
        await tester.tap(find.text('Leave'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Disband Party'));
        await tester.pumpAndSettle();
        final button = find.widgetWithText(SDeckSolidButton, 'Disband');
        final oldConfirm = tester.widget<SDeckSolidButton>(button).onPressed!;
        if (change == 'error') {
          updates.addError(const PartyFailure(PartyError.network));
        } else {
          updates.add(
            change == 'removed'
                ? fixtures.lobby().copyWith(
                  hostId: 'guest',
                  members: {'guest': fixtures.lobby().members['guest']!},
                )
                : change == 'closed'
                ? fixtures.lobby().copyWith(phase: PartyPhase.closed)
                : fixtures.lobby().copyWith(hostId: 'guest'),
          );
        }
        await tester.pumpAndSettle();
        if (['closed', 'removed', 'error'].contains(change)) {
          expect(button, findsNothing);
          expect(find.text('Home'), findsOneWidget);
        } else {
          expect(tester.widget<SDeckSolidButton>(button).enabled, isFalse);
          expect(tester.widget<SDeckSolidButton>(button).onPressed, isNull);
          expect(find.textContaining('Disband is unavailable.'), findsOneWidget);
        }
        // Even a callback captured before the rebuild cannot bypass the final guard.
        oldConfirm();
        await tester.pumpAndSettle();
        expect(repo.disbands, isEmpty);
      },
    );
  }

  for (final changed in ['host', 'started']) {
    testWidgets('open game settings disable saving after $changed changes', (
      tester,
    ) async {
      final updates = StreamController<Party?>();
      addTearDown(updates.close);
      final repo = LateStateRepository();
      await mount(tester, repo, updates);
      // IA: Follow the approved options menu to edit the selected game.
      await tester.tap(find.byKey(const ValueKey('party-options')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Game Settings'));
      await tester.pumpAndSettle();
      final button = find.widgetWithText(SDeckSolidButton, 'Save & Continue');
      final oldSave = tester.widget<SDeckSolidButton>(button).onPressed!;
      updates.add(
        changed == 'host'
            ? fixtures.lobby().copyWith(hostId: 'guest')
            : fixtures.lobby().copyWith(phase: PartyPhase.playing),
      );
      await tester.pumpAndSettle();
      expect(tester.widget<SDeckSolidButton>(button).enabled, isFalse);
      oldSave();
      await tester.pumpAndSettle();
      expect(repo.games, isEmpty);
    });
  }
}
