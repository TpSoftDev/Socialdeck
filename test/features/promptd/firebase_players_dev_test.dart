import 'dart:async';
import 'package:socialdeck/shared/session_save_guard.dart';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:socialdeck/dev_tools/firebase_players_dev.dart';

void main() {
  testWidgets('switch reset removes outgoing gameplay above the saved party route', (tester) async {
    final router=GoRouter(initialLocation:'/party',routes:[
      GoRoute(path:'/home',builder:(_,__)=>const Scaffold(body:Text('Home'))),
      GoRoute(path:'/party',builder:(_,__)=>const Scaffold(body:Text('Party'))),
    ]);
    await tester.pumpWidget(MaterialApp.router(routerConfig:router));
    router.routerDelegate.navigatorKey.currentState!.push(MaterialPageRoute<void>(builder:(_)=>const Scaffold(body:Text('Old player game'))));
    await tester.pumpAndSettle();
    expect(find.text('Old player game'),findsOneWidget);
    resetDevPlayerRoute(router);
    await tester.pumpAndSettle();
    expect(find.text('Old player game'),findsNothing);
    expect(find.text('Home'),findsOneWidget);
    router.go('/party');await tester.pumpAndSettle();
    expect(find.text('Party'),findsOneWidget);
    await tester.pumpWidget(const SizedBox());router.dispose();
  });
  test('save guard releases after success and failure', () async {
    final guard = SessionSaveGuard();
    final pending = Completer<void>();
    final save = guard.run(() => pending.future);
    expect(guard.saving, true);
    pending.complete();
    await save;
    expect(guard.saving, false);
    await expectLater(guard.run(() async => throw StateError('failed')), throwsStateError);
    expect(guard.saving, false);
  });

  test(
    'switching restores independent destinations; fresh start clears them',
    () {
      final history = DevPlayerDestinations();
      expect(history.destination('host'), '/home');
      history.remember('host', '/home/party/123456');
      history.remember('player2', '/cards');
      history.remember('host', '/dev/tools/promptd');
      expect(history.destination('host'), '/home/party/123456');
      expect(history.destination('player2'), '/cards');
      expect(history.destination('player3'), '/home');
      history.reset();
      expect(history.destination('host'), '/home');
      expect(history.destination('player2'), '/home');
    },
  );

  testWidgets(
    'account toolbar renders above router without an overlay ancestor',
    (tester) async {
      final session = FirebasePlayerTestSession.instance;
      session.enabled = true;
      session.count = 8;
      final router = GoRouter(
        routes: [
          GoRoute(
            path: '/',
            builder: (_, __) => const Scaffold(body: Text('Game screen')),
          ),
        ],
      );
      addTearDown(() {
        session.enabled = false;
        session.count = 4;
        router.dispose();
      });
      await tester.pumpWidget(
        MaterialApp.router(
          routerConfig: router,
          builder:
              (_, child) =>
                  FirebasePlayerSwitcher(router: router, child: child!),
        ),
      );
      expect(find.byType(ChoiceChip), findsNWidgets(8));
      expect(find.text('Game screen'), findsOneWidget);
      final pending = Completer<void>();
      final save = SessionSaveGuard.instance.run(() => pending.future);
      await tester.pump();
      expect(tester.widgetList<ChoiceChip>(find.byType(ChoiceChip)).every((chip) => chip.onSelected == null), true);
      expect(find.textContaining('Saving cards'), findsOneWidget);
      pending.complete();
      await save;
      await tester.pump();
      expect(tester.widgetList<ChoiceChip>(find.byType(ChoiceChip)).every((chip) => chip.onSelected != null), true);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    },
  );

  List<Map<String, String>> accounts() => List.generate(
    8,
    (i) => {
      'uid': 'test-$i',
      'email': 'p$i@example.com',
      'password': 'fixture-password',
      'username': 'Player $i',
    },
  );
  test(
    'loads eight distinct identities without exposing credentials in labels',
    () {
      final players = parseDevPlayers(jsonEncode(accounts()));
      expect(players.length, 8);
      expect(players[0].name, 'Player 0');
    },
  );
  test(
    'rejects missing accounts, incomplete credentials and duplicate identities',
    () {
      expect(() => parseDevPlayers('[]'), throwsFormatException);
      final incomplete = accounts()..first.remove('password');
      expect(
        () => parseDevPlayers(jsonEncode(incomplete)),
        throwsFormatException,
      );
      final duplicate = accounts();
      duplicate[7]['uid'] = duplicate[0]['uid']!;
      expect(
        () => parseDevPlayers(jsonEncode(duplicate)),
        throwsFormatException,
      );
    },
  );
}
