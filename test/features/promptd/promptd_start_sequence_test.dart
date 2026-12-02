import 'package:flutter/material.dart';
import 'package:socialdeck/features/promptd/providers/promptd_game_provider.dart';
import 'package:socialdeck/features/promptd/domain/promptd_room_fixture.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:socialdeck/design_system/index.dart';
import 'package:socialdeck/features/promptd/presentation/ready/promptd_start_sequence.dart';
import 'package:socialdeck/features/promptd/presentation/ready/game_start_countdown_view.dart';

void main() {
  test(
    'readiness requires prompts for every match, not just the host match',
    () {
      PromptdGameState game(List<String> prompts) {
        final matches =
            prompts
                .map((p) => PromptdPlacedMatch(promptId: p, slots: const []))
                .toList();
        return PromptdGameState(
          gameId: 'g',
          partyId: '123456',
          currentRound: 1,
          roundAmount: 3,
          phase: 'picking',
          mine: const PromptdPlacedMatch(promptId: '', slots: []),
          payload: matches,
        );
      }

      expect(game([]).currentRoundPromptsReady, false);
      expect(game(['One prompt', '']).currentRoundPromptsReady, false);
      expect(game(['One prompt', '  ']).currentRoundPromptsReady, false);
      expect(
        game(['One prompt', 'Other prompt']).currentRoundPromptsReady,
        true,
      );
    },
  );

  testWidgets('returning to a player uses elapsed time instead of replaying', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final began = tester.binding.clock.now();
    Widget screen() => MaterialApp(theme: SDeckAppTheme.light,
      home: Scaffold(body: PromptdStartSequence(startedAt: began,
        now: tester.binding.clock.now, ready: false, onComplete: () {})));
    await tester.pumpWidget(screen());
    await tester.pump(const Duration(seconds: 2));
    expect(tester.widget<GameStartCountdownView>(find.byType(GameStartCountdownView)).seconds, 3);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 10));
    await tester.pumpWidget(screen());
    expect(find.byType(GameStartCountdownView), findsNothing);
    await tester.pumpWidget(const SizedBox());
  });
  testWidgets(
    'real start counts 5 to 0, keeps intro, then waits for readiness',
    (tester) async {
      var ready = false;
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      var completed = 0;
      late StateSetter change;
      await tester.pumpWidget(
        MaterialApp(
          theme: SDeckAppTheme.light,
          home: Scaffold(
            body: StatefulBuilder(
              builder: (context, setState) {
                change = setState;
                return PromptdStartSequence(
                  now: tester.binding.clock.now,
                  ready: ready,
                  onComplete: () => completed++,
                );
              },
            ),
          ),
        ),
      );
      for (var n = 5; n >= 0; n--) {
        expect(
          tester
              .widget<GameStartCountdownView>(
                find.byType(GameStartCountdownView),
              )
              .seconds,
          n,
        );
        if (n > 0) await tester.pump(const Duration(seconds: 1));
      }
      await tester.pump(const Duration(milliseconds: 200));
      await tester.pump(const Duration(milliseconds: 800));
      await tester.pump(const Duration(milliseconds: 800));
      await tester.pump(const Duration(milliseconds: 4200));
      expect(completed, 0);
      await tester.pump(const Duration(seconds: 60));
      expect(completed, 0);
      expect(
        find.textContaining('Round 1 prompts are not ready'),
        findsOneWidget,
      );
      change(() => ready = true);
      await tester.pump();
      expect(completed, 1);
      await tester.pump();
      expect(completed, 1);
      await tester.pumpWidget(const SizedBox());
    },
  );
  testWidgets('early AI completion does not skip countdown or intro', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    var completed = 0;
    await tester.pumpWidget(
      MaterialApp(
        theme: SDeckAppTheme.light,
        home: Scaffold(
          body: PromptdStartSequence(
                  now: tester.binding.clock.now,
            ready: true,
            onComplete: () => completed++,
          ),
        ),
      ),
    );
    for (var n = 0; n < 5; n++) {
      await tester.pump(const Duration(seconds: 1));
    }
    expect(completed, 0);
    await tester.pump(const Duration(milliseconds: 200));
    await tester.pump(const Duration(milliseconds: 800));
    await tester.pump(const Duration(milliseconds: 800));
    expect(completed, 0);
    await tester.pump(const Duration(milliseconds: 4200));
    await tester.pump();
    expect(completed, 1);
    await tester.pumpWidget(const SizedBox());
  });
  testWidgets('tutorial follows countdown; leaving cancels pending callbacks', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    var completed = 0;
    await tester.pumpWidget(
      MaterialApp(
        theme: SDeckAppTheme.light,
        home: PromptdStartSequence(
                  now: tester.binding.clock.now,
          ready: false,
          tutorial: true,
          onComplete: () => completed++,
        ),
      ),
    );
    for (var n = 0; n < 5; n++) {
      await tester.pump(const Duration(seconds: 1));
    }
    await tester.pump(const Duration(milliseconds: 200));
    expect(completed, 0);
    await tester.pump(const Duration(milliseconds: 5800));
    await tester.pump();
    expect(completed, 1);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 70));
    expect(tester.takeException(), isNull);
  });
}
