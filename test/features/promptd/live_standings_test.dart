import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:socialdeck/design_system/index.dart';
import 'package:socialdeck/features/promptd/domain/promptd_standing.dart';
import 'package:socialdeck/features/promptd/presentation/standings/live_standings_view.dart';
import 'package:socialdeck/features/promptd/presentation/standings/standings_phase_view.dart';

void main(){
 final rows=[for(final entry in [('Amy',1),('Ben',2),('Cal',2),('Dana',3)])
  PromptdStanding(playerId:entry.$1,playerName:entry.$1,points:100-entry.$2*10,rank:entry.$2)];
 testWidgets('final reveal restores elapsed progress and preserves tied podium colors',(tester) async {
  await tester.pumpWidget(MaterialApp(theme:SDeckAppTheme.light,home:LiveStandingsView(
    standings:rows,startedAt:DateTime.now().subtract(const Duration(seconds:12)),round:5,isFinal:true)));
  final board=tester.widget<StandingsPhaseView>(find.byType(StandingsPhaseView));
  expect(board.round,'Final');expect(board.revealedContent,4);
  expect(board.entries.map((p)=>p.standing),[
    SDeckLeaderboardStanding.gold,SDeckLeaderboardStanding.silver,
    SDeckLeaderboardStanding.silver,SDeckLeaderboardStanding.bronze]);
  expect(tester.takeException(),isNull);
  await tester.pumpWidget(const SizedBox());
 });
 testWidgets('round reveal starts blank with the actual round label',(tester) async {
  await tester.pumpWidget(MaterialApp(theme:SDeckAppTheme.light,home:LiveStandingsView(
    standings:rows,startedAt:DateTime.now(),round:2,isFinal:false)));
  final board=tester.widget<StandingsPhaseView>(find.byType(StandingsPhaseView));
  expect(board.round,'Round 2');expect(board.showChrome,false);expect(board.revealedContent,0);
  await tester.pumpWidget(const SizedBox());
 });

 testWidgets('final announcement precedes standings, then host gets conclusion actions', (tester) async {
  var replay=0;
  Widget screen(int elapsed,bool host)=>MaterialApp(theme:SDeckAppTheme.light,home:LiveStandingsView(
   standings:rows,startedAt:DateTime.now().subtract(Duration(seconds:elapsed)),round:5,isFinal:true,
   isHost:host,onPlayAgain:()=>replay++));
  await tester.pumpWidget(screen(2,true));
  expect(find.text('Game Over!'),findsOneWidget);
  expect(find.byType(StandingsPhaseView),findsNothing);
  await tester.pumpWidget(screen(30,true));
  expect(find.text('Thanks for playing!'),findsOneWidget);
  await tester.ensureVisible(find.text('Play Again'));
  await tester.tap(find.text('Play Again'));expect(replay,1);
  await tester.pumpWidget(screen(30,false));
  expect(find.text('Play Again'),findsNothing);
  expect(find.text('Change Settings'),findsNothing);
  expect(find.text('Back to Party'),findsOneWidget);
  await tester.pumpWidget(const SizedBox());
 });
}
