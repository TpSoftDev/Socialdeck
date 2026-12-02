import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:socialdeck/design_system/index.dart';
import 'package:socialdeck/features/games/domain/game_setup_state.dart';
import 'package:socialdeck/features/games/providers/game_setup_provider.dart';
import 'package:socialdeck/features/games/data/mock_game_setup_repository.dart';
import 'package:socialdeck/features/games/presentation/pages/party_topics_examples_dialog.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    final loader = FontLoader('Poppins')
      ..addFont(rootBundle.load('assets/fonts/Poppins-Regular.ttf'));
    await loader.load();
  });
  test(
    'approvals keep exact reviewed text and new generation clears them',
    () async {
      final setup = GameSetupNotifier(MockGameSetupRepository());
      addTearDown(setup.dispose);
      await setup.generatePrompts();
      setup.approveExample(0);
      setup.approveExample(2);
      setup.approveExample(0);
      expect(setup.state.approvedExamples, [
        setup.state.examplePrompts![0],
        setup.state.examplePrompts![2],
      ]);
      await setup.generatePrompts();
      expect(setup.state.approvedExamples, isEmpty);
    },
  );

  testWidgets(
    'Figma promptTopicsDialog uses SDeckDialog for Topics and Examples views',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final draft = GameSetupState(
        groupCategories: const ['Friends'],
        selectedTopics: const ['Memes'],
        styleLevel: 'wild',
        groupDescription: List.filled(60, 'Group description.').join(' '),
        examplePrompts: const ['Rejected', 'Approved first', 'Approved second'],
        approvedExamples: const ['Approved first', 'Approved second'],
      );
      await tester.pumpWidget(
        MaterialApp(
          theme: SDeckAppTheme.light,
          home: Scaffold(body: PartyTopicsExamplesDialog(draft: draft)),
        ),
      );
      expect(find.byType(SDeckDialog), findsOneWidget);
      expect(find.text('Topics'), findsOneWidget);
      expect(find.text("Who's playing?"), findsOneWidget);
      expect(find.text('Friends'), findsOneWidget);
      expect(find.text('What topics?'), findsOneWidget);
      expect(find.text('Memes'), findsOneWidget);
      expect(find.text('How far to take?'), findsOneWidget);
      expect(find.text('Unhinged'), findsOneWidget);
      expect(find.text('About your group'), findsOneWidget);

      final toggle = find.byKey(const ValueKey('summary-toggle'));
      final close = find.byKey(const ValueKey('summary-close'));
      // Figma promptTopicsDialog (6535:10013): Examples/Topics outline on left, Close solid on right.
      expect(tester.getCenter(toggle).dx, lessThan(tester.getCenter(close).dx));

      await tester.ensureVisible(toggle);
      await tester.tap(toggle);
      await tester.pumpAndSettle();
      expect(find.text('Examples'), findsOneWidget);
      expect(find.text('Similar Prompts'), findsOneWidget);
      expect(find.text('“Approved first”'), findsOneWidget);
      expect(find.text('1 of 2'), findsOneWidget);
      await tester.drag(
        find.byKey(const ValueKey('example-carousel')),
        const Offset(-250, 0),
      );
      await tester.pumpAndSettle();
      expect(find.text('2 of 2'), findsOneWidget);
      expect(find.text('“Approved second”').hitTestable(), findsOneWidget);
      await tester.tap(find.byTooltip('Previous example'));
      await tester.pumpAndSettle();
      expect(find.text('1 of 2'), findsOneWidget);
      expect(find.text('“Approved first”').hitTestable(), findsOneWidget);
      expect(find.textContaining('Rejected'), findsNothing);
    },
  );

  testWidgets('empty approved examples shows empty copy on Examples view', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: SDeckAppTheme.light,
        home: const Scaffold(
          body: PartyTopicsExamplesDialog(draft: GameSetupState()),
        ),
      ),
    );
    await tester.tap(find.byKey(const ValueKey('summary-toggle')));
    await tester.pumpAndSettle();
    expect(find.text('Similar Prompts'), findsOneWidget);
    expect(find.text('No examples approved yet.'), findsOneWidget);
  });
}
