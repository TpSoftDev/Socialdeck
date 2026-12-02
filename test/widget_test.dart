import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:socialdeck/config/routes/routes.dart';
import 'package:socialdeck/main.dart';

void main() {
  testWidgets('app renders its router and navigates without replacing the shell', (tester) async {
    final router = GoRouter(routes: [
      GoRoute(path: '/', builder: (context, _) => Scaffold(
        body: TextButton(onPressed: () => context.go('/next'), child: const Text('Open route')),
      )),
      GoRoute(path: '/next', builder: (_, __) => const Scaffold(body: Text('Route opened'))),
    ]);
    addTearDown(router.dispose);
    // Isolate app composition from live Firebase; feature tests cover auth guards.
    await tester.pumpWidget(ProviderScope(overrides: [
      goRouterProvider.overrideWith((ref) => router),
    ], child: const MyApp()));
    await tester.pumpAndSettle();
    expect(find.byType(MaterialApp), findsOneWidget);
    expect(tester.widget<MaterialApp>(find.byType(MaterialApp)).title, 'Socialdeck');
    await tester.tap(find.text('Open route'));
    await tester.pumpAndSettle();
    expect(find.text('Route opened'), findsOneWidget);
    expect(find.text('Open route'), findsNothing);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
