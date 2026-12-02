import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:socialdeck/design_system/index.dart';
import 'package:socialdeck/dev_tools/game_start_preview_page.dart';
import 'package:socialdeck/features/promptd/presentation/ready/game_start_countdown_view.dart';

void main() {
  Future<void> open(WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: SDeckAppTheme.light,
        home: const GameStartPreviewPage(),
      ),
    );
    await tester.tap(find.text('Start preview'));
    await tester.pump();
  }

  Future<void> intro(WidgetTester tester) async {
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(seconds: 1));
    }
    await tester.pump(const Duration(milliseconds: 200));
    await tester.pump(const Duration(milliseconds: 800));
    await tester.pump(const Duration(milliseconds: 800));
    await tester.pump(const Duration(seconds: 3));
  }

  testWidgets('counts 5 through 0; readiness cannot bypass introduction', (
    tester,
  ) async {
    await open(tester);
    await tester.tap(find.text('Mark prompts ready'));
    await tester.pump();
    for (var value = 5; value >= 0; value--) {
      expect(
        tester
            .widget<GameStartCountdownView>(find.byType(GameStartCountdownView))
            .seconds,
        value,
      );
      if (value > 0) await tester.pump(const Duration(seconds: 1));
    }
    expect(find.text('Round 1 unlocked (preview only).'), findsNothing);
    await tester.pump(const Duration(milliseconds: 200));
    await tester.pump(const Duration(milliseconds: 800));
    await tester.pump(const Duration(milliseconds: 800));
    await tester.pump(const Duration(seconds: 3));
    expect(find.text('Round 1 unlocked (preview only).'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });
  testWidgets(
    'holds artwork until ready, replay resets and exit cancels timers',
    (tester) async {
      await open(tester);
      await intro(tester); // 9.8 seconds: simulated prompts arrive at 10.
      expect(find.text('Round 1 unlocked (preview only).'), findsNothing);
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.text('Round 1 unlocked (preview only).'), findsOneWidget);
      await tester.tap(find.text('Replay'));
      await tester.pump();
      expect(
        tester
            .widget<GameStartCountdownView>(find.byType(GameStartCountdownView))
            .seconds,
        5,
      );
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 30));
      expect(tester.takeException(), isNull);
    },
  );
}
