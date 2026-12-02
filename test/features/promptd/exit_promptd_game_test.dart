import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:socialdeck/features/promptd/presentation/exit_promptd_game.dart';

void main() {
  testWidgets('end of game removes imperative route when router already says Home', (tester) async {
    late BuildContext homeContext;
    late BuildContext gameContext;
    final router = GoRouter(initialLocation: '/home', routes: [
      GoRoute(path: '/home', builder: (context, state) {
        homeContext = context;
        return const Scaffold(body: Text('Home screen'));
      }),
    ]);
    addTearDown(router.dispose);
    await tester.pumpWidget(MaterialApp.router(routerConfig: router));
    await tester.pumpAndSettle();
    for (var player = 1; player <= 4; player++) {
      Navigator.of(homeContext, rootNavigator: true).push(MaterialPageRoute<void>(builder: (context) {
        gameContext = context;
        return Scaffold(body: Text('Game player $player'));
      }));
      await tester.pumpAndSettle();
      expect(find.text('Home screen'), findsNothing);
      exitPromptdGame(gameContext);
      await tester.pumpAndSettle();
      expect(find.text('Home screen'), findsOneWidget);
      expect(find.text('Game player $player'), findsNothing);
      expect(tester.takeException(), isNull);
    }
  });
}
