/*------------------------ promptd_handoff_test.dart ------------------------*/
// Verifies Section 9 (Handoff): pair and throuple payloads reveal and stack
// 2 or 3 cards respectively, and points/outcomes are passed through unchanged.
/*--------------------------------------------------------------------------*/

//-------------------------------- Imports --------------------------------//
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:socialdeck/design_system/index.dart';
import 'package:socialdeck/features/promptd/domain/promptd_room_fixture.dart';
import 'package:socialdeck/features/promptd/domain/promptd_vote_handoff.dart';
import 'package:socialdeck/features/promptd/domain/promptd_vote_models.dart';
import 'package:socialdeck/features/promptd/presentation/promptd_round_flow_page.dart';
import 'package:socialdeck/features/promptd/presentation/results/promptd_results_phase_view.dart';
import 'package:socialdeck/features/promptd/presentation/reveal/promptd_scenario_reveal_view.dart';
import 'package:socialdeck/features/promptd/presentation/voting/promptd_voting_phase_view.dart';
import 'package:socialdeck/features/promptd/presentation/voting/widgets/promptd_submission_band.dart';

//--------------------------------- Tests ---------------------------------//
void main() {
  test('empty prompt ids become Prompt 1 and Prompt 2', () {
    expect(
      promptdPromptLabel(promptId: '', matchIndex: 0),
      'Prompt 1',
    );
    expect(
      promptdPromptLabel(promptId: '', matchIndex: 1),
      'Prompt 2',
    );
    expect(
      promptdPromptLabel(promptId: 'A real prompt.', matchIndex: 0),
      'A real prompt.',
    );
    expect(promptdPromptLabel(promptId: '', matchIndex: -1), '—');
  });

  test('reveal stage count matches submission count for pair and throuple', () {
    final pairStages = PromptdRoundFlowPage.revealStagesForCount(2);
    final throupleStages = PromptdRoundFlowPage.revealStagesForCount(3);

    expect(
      pairStages.where(
        (stage) =>
            stage == PromptdRevealStage.firstCard ||
            stage == PromptdRevealStage.secondCard ||
            stage == PromptdRevealStage.thirdCard,
      ),
      const [PromptdRevealStage.firstCard, PromptdRevealStage.secondCard],
    );

    expect(
      throupleStages.where(
        (stage) =>
            stage == PromptdRevealStage.firstCard ||
            stage == PromptdRevealStage.secondCard ||
            stage == PromptdRevealStage.thirdCard,
      ),
      const [
        PromptdRevealStage.firstCard,
        PromptdRevealStage.secondCard,
        PromptdRevealStage.thirdCard,
      ],
    );
  });

  testWidgets('four-player pair payload reveals 2 cards and stacks 2', (
    tester,
  ) async {
    final room = PromptdRoomFixture.four().placeCard(0);
    final scenario = promptdScenarioFromMatch(
      match: room.payload.first,
      roundNumber: 1,
      matchIndex: 0,
      brightness: Brightness.light,
    );

    expect(scenario.submissions.length, 2);

    await _pump(
      tester,
      PromptdScenarioRevealView(
        scenario: scenario,
        stage: PromptdRevealStage.secondCard,
      ),
    );
    expect(find.byType(PromptdSubmissionBand), findsOneWidget);
    expect(
      tester
          .widget<PromptdSubmissionBand>(find.byType(PromptdSubmissionBand))
          .submission
          .rank,
      2,
    );

    await _pump(
      tester,
      PromptdVotingPhaseView(scenario: scenario, remainingSeconds: 15),
    );
    expect(find.byType(PromptdSubmissionBand), findsNWidgets(2));
    expect(find.text('#1'), findsOneWidget);
    expect(find.text('#2'), findsOneWidget);
  });

  testWidgets('five-player throuple payload reveals 3 cards and stacks 3', (
    tester,
  ) async {
    final room = PromptdRoomFixture.five().placeCard(0);
    final throupleMatch = room.payload[1];
    final scenario = promptdScenarioFromMatch(
      match: throupleMatch,
      roundNumber: 1,
      matchIndex: 1,
      brightness: Brightness.light,
    );

    expect(scenario.submissions.length, 3);

    await _pump(
      tester,
      PromptdScenarioRevealView(
        scenario: scenario,
        stage: PromptdRevealStage.thirdCard,
      ),
    );
    expect(find.byType(PromptdSubmissionBand), findsOneWidget);
    expect(
      tester
          .widget<PromptdSubmissionBand>(find.byType(PromptdSubmissionBand))
          .submission
          .rank,
      3,
    );

    await _pump(
      tester,
      PromptdVotingPhaseView(scenario: scenario, remainingSeconds: 15),
    );
    expect(find.byType(PromptdSubmissionBand), findsNWidgets(3));
    expect(find.text('#1'), findsOneWidget);
    expect(find.text('#2'), findsOneWidget);
    expect(find.text('#3'), findsOneWidget);
  });

  testWidgets('results view keeps supplied points and Double Kill untouched', (
    tester,
  ) async {
    final room = PromptdRoomFixture.five().placeCard(0);
    final scenario = promptdScenarioFromMatch(
      match: room.payload[1],
      roundNumber: 1,
      matchIndex: 1,
      brightness: Brightness.light,
    );

    await _pump(
      tester,
      PromptdResultsPhaseView(scenario: scenario, results: emptyPromptdResults),
    );
    await tester.pumpAndSettle();
    expect(find.text('Double Kill!'), findsNothing);

    final suppliedResults = PromptdRoundResults(
      entries: [
        PromptdVoteResult(
          submissionId: scenario.submissions[0].id,
          voterIds: const ['amy', 'eli', 'cal'],
          points: 200,
          outcome: PromptdOutcome.doubleKill,
        ),
      ],
      winningSubmissionIds: [scenario.submissions[0].id],
      playerScoreChange: 200,
    );

    await _pump(
      tester,
      PromptdResultsPhaseView(
        scenario: scenario,
        results: suppliedResults,
        showKillReveal: true,
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Double Kill!'), findsOneWidget);
    expect(find.text('+200'), findsWidgets);
  });

  testWidgets('unplaced player stays an empty slot in the voting payload', (
    tester,
  ) async {
    // Amy never places a card; her slot stays null in the payload.
    final room = PromptdRoomFixture.four();
    final scenario = promptdScenarioFromMatch(
      match: room.payload.first,
      roundNumber: 1,
      matchIndex: 0,
      brightness: Brightness.light,
    );

    expect(scenario.submissions[0].imagePath, isNull);
    expect(scenario.submissions[1].imagePath, isNotNull);

    await _pump(
      tester,
      PromptdScenarioRevealView(
        scenario: scenario,
        stage: PromptdRevealStage.firstCard,
      ),
    );
    expect(find.byType(PromptdSubmissionBand), findsOneWidget);
    expect(
      tester
          .widget<PromptdSubmissionBand>(find.byType(PromptdSubmissionBand))
          .submission
          .imagePath,
      isNull,
    );

    await _pump(
      tester,
      PromptdVotingPhaseView(scenario: scenario, remainingSeconds: 15),
    );
    expect(find.byType(PromptdSubmissionBand), findsNWidgets(2));
  });
}

Future<void> _pump(WidgetTester tester, Widget child) async {
  await tester.pumpWidget(
    MaterialApp(
      theme: SDeckAppTheme.light,
      home: Scaffold(body: child),
    ),
  );
  await tester.pump();
}
