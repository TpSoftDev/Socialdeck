import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:socialdeck/design_system/index.dart';
import 'package:socialdeck/features/promptd/presentation/round/waiting_free_phase_view.dart';
import 'package:socialdeck/features/promptd/presentation/round/waiting_plus_phase_view.dart';

void main() {
  for (final plus in [false, true]) {
    testWidgets('${plus ? "Plus" : "Free"} waiting allows Back only while choosing', (tester) async {
      var returned = 0;
      Widget screen(int seconds) => MaterialApp(
        theme: SDeckAppTheme.light,
        home: Scaffold(body: plus
          ? WaitingPlusPhaseView(showChrome: true, showWait: true, timerValue: '$seconds', onBackToCards: seconds > 0 ? () => returned++ : null)
          : WaitingFreePhaseView(showChrome: true, showWait: true, timerValue: '$seconds', onBackToCards: seconds > 0 ? () => returned++ : null)),
      );
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(screen(12));
      expect(find.text('12'), findsOneWidget);
      await tester.ensureVisible(find.text('Change Card'));
      await tester.tap(find.text('Change Card'));
      expect(returned, 1);
      await tester.pumpWidget(screen(5));
      expect(find.text('5'), findsOneWidget);
      await tester.pumpWidget(screen(0));
      expect(find.text('Change Card'), findsNothing);
    });
  }
}
