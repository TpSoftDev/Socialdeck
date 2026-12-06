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
import 'package:socialdeck/features/promptd/presentation/results/promptd_point_results_view.dart';
import 'package:socialdeck/features/promptd/presentation/reveal/promptd_scenario_reveal_view.dart';
import 'package:socialdeck/features/promptd/presentation/voting/promptd_voting_phase_view.dart';

//--------------------------------- Tests ---------------------------------//
void main() {
  testWidgets('test voting screen displays the server-supplied thirty-second clock', (tester) async {
    final scenario=promptdScenarioFromMatch(match:PromptdRoomFixture.four().payload.first,
      roundNumber:1,matchIndex:0,brightness:Brightness.light);
    await _pump(tester,PromptdVotingPhaseView(scenario:scenario,remainingSeconds:30));
    expect(find.text('30'),findsOneWidget);
  });
  testWidgets('live flow waits for finalized data and catches up after switching players', (tester) async {
    final scenario = promptdScenarioFromMatch(match: PromptdRoomFixture.four().payload.first,
      roundNumber: 1, matchIndex: 0, brightness: Brightness.light);
    Widget flow(DateTime? started) => PromptdRoundFlowPage(
      scenario: scenario, requireFinalizedResults: true,
      resultsStartedAt: started,
      results: const PromptdRoundResults(entries: [], playerScoreChange: 10),
      secondsLeft: 0,
      presentationStartedAt: DateTime.now().subtract(const Duration(minutes: 2)),
    );
    await _pump(tester, flow(null));
    await tester.pump(const Duration(seconds: 1));
    expect(find.byType(PromptdResultsPhaseView), findsNothing);
    await _pump(tester, flow(DateTime.now().subtract(const Duration(seconds: 6))));
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.byType(PromptdResultsPhaseView), findsOneWidget);
    expect(find.text('Voting Time!'), findsNothing);
    await tester.pumpWidget(const SizedBox());
  });
  testWidgets('competitor sees You with a circle and cannot vote on either card', (tester) async {
    final scenario = promptdScenarioFromMatch(match: PromptdRoomFixture.four().payload.first,
      roundNumber: 1, matchIndex: 0, brightness: Brightness.light);
    var votes = 0;
    await _pump(tester, PromptdVotingPhaseView(scenario: scenario,
      remainingSeconds: 15, currentPlayerId: scenario.submissions.first.playerId,
      onVoteSelected: (_) => votes++));
    final rows = tester.widgetList<SDeckVoteTarget>(find.byType(SDeckVoteTarget)).toList();
    expect(rows.first.caption, 'You');
    expect(rows.first.selected, true);
    expect(rows.first.voters, hasLength(1));
    for(final row in find.byType(SDeckVoteTarget).evaluate()) {
      final tap = row.findAncestorWidgetOfExactType<GestureDetector>();
      expect(tap?.onTap, isNull);
    }
    expect(votes, 0);
  });
  testWidgets('finalized scores show voter reward only to eligible voters', (tester) async {
    final scenario = promptdScenarioFromMatch(match: PromptdRoomFixture.four().payload.first,
      roundNumber: 1, matchIndex: 0, brightness: Brightness.light);
    final display = PromptdMatchDisplay(matchId: 'm', outcome: 'winner',
      winnerIds: [scenario.submissions.first.playerId!], players: const [], missingVoters: const []);
    final results = PromptdRoundResults(entries: [
      PromptdVoteResult(submissionId: scenario.submissions[0].id,voterIds: const ['v1','v2','v3'],points:60),
      PromptdVoteResult(submissionId: scenario.submissions[1].id,voterIds: const ['v4','v5'],points:20),
    ], playerScoreChange: -50);
    for(final viewer in ['voter',scenario.submissions.first.playerId!]) {
      await _pump(tester, PromptdResultsPhaseView(scenario: scenario,results: results,display: display,viewerId: viewer));
      await tester.pump(const Duration(seconds: 1));
      final result = tester.widget<PromptdPointResultsView>(find.byType(PromptdPointResultsView));
      expect(result.entries[0].points,60);
      expect(result.entries[1].points,20);
      expect(result.entries.where((e) => e.layout == PromptdPointLayout.compact).map((e) => e.points),
          viewer == 'voter' ? [-50] : isEmpty);
      expect(result.entries.first.announcement,'Winner!');
      expect(result.entries.first.cardImagePath,scenario.submissions.first.imagePath);
    }
  });

  testWidgets('vote selection shows label and circle, and moves both when changed', (tester) async {
    tester.view.physicalSize = const Size(390, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final scenario = promptdScenarioFromMatch(
      match: PromptdRoomFixture.four().payload.first,
      roundNumber: 1, matchIndex: 0, brightness: Brightness.light,
    );
    String? selected;
    await _pump(tester, StatefulBuilder(builder: (context, setState) =>
      PromptdVotingPhaseView(
        scenario: scenario, remainingSeconds: 15,
        currentPlayerId: 'spectator', selectedSubmissionId: selected,
        onVoteSelected: (id) => setState(() => selected = id),
      )));
    expect(find.text('Selected'), findsNothing);
    for (final index in [0, 1]) {
      final row = find.byType(SDeckVoteTarget).at(index);
      await tester.ensureVisible(row);
      await tester.tap(row);
      await tester.pump();
      expect(selected, scenario.submissions[index].id);
      expect(find.text('Selected'), findsOneWidget);
      final rows = tester.widgetList<SDeckVoteTarget>(find.byType(SDeckVoteTarget)).toList();
      expect(rows[index].selected, true);
      expect(rows[index].voters, hasLength(1));
      expect(rows[1-index].selected, false);
      expect(rows[1-index].voters, isEmpty);
      expect(find.descendant(of: row, matching: find.byType(SDeckProfileCardPlaceholder)), findsOneWidget);
      expect(tester.takeException(), isNull);
    }
  });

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
    expect(find.byType(SDeckVoteTarget), findsOneWidget);
    expect(find.text('#2'), findsOneWidget);

    await _pump(
      tester,
      PromptdVotingPhaseView(scenario: scenario, remainingSeconds: 15),
    );
    expect(find.byType(SDeckVoteTarget), findsNWidgets(2));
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
    expect(find.byType(SDeckVoteTarget), findsOneWidget);
    expect(find.text('#3'), findsOneWidget);

    await _pump(
      tester,
      PromptdVotingPhaseView(scenario: scenario, remainingSeconds: 15),
    );
    expect(
      find.byType(SDeckVoteTarget, skipOffstage: false),
      findsNWidgets(3),
    );
    expect(find.text('#1', skipOffstage: false), findsOneWidget);
    expect(find.text('#2', skipOffstage: false), findsOneWidget);
    expect(find.text('#3', skipOffstage: false), findsOneWidget);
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
    expect(find.text('Double Kill'), findsNothing);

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
        display: PromptdMatchDisplay(
          matchId: 'r1m2',
          outcome: 'doubleKill',
          winnerIds: [scenario.submissions[0].playerId ?? ''],
          players: const [],
          missingVoters: const [],
        ),
        showKillReveal: true,
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Double Kill'), findsOneWidget);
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
    expect(find.byType(SDeckVoteTarget), findsOneWidget);
    expect(find.text('#1'), findsOneWidget);

    await _pump(
      tester,
      PromptdVotingPhaseView(scenario: scenario, remainingSeconds: 15),
    );
    expect(find.byType(SDeckVoteTarget), findsNWidgets(2));
  });
  testWidgets('returning after the vote deadline catches up to results', (tester) async {
    final room = PromptdRoomFixture.four();
    final scenario = promptdScenarioFromMatch(match: room.payload.first,
      roundNumber: 1, matchIndex: 0, brightness: Brightness.light);
    await _pump(tester, PromptdRoundFlowPage(
      scenario: scenario,
      results: const PromptdRoundResults(entries: [], playerScoreChange: 0),
      secondsLeft: 0,
      presentationStartedAt: DateTime.now().subtract(const Duration(minutes: 2)),
    ));
    await tester.pumpAndSettle();
    expect(find.byType(PromptdResultsPhaseView), findsOneWidget);
    expect(find.text('Voting Time!'), findsNothing);
    await tester.pumpWidget(const SizedBox());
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
