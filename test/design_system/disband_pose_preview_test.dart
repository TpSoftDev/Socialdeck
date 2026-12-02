import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:socialdeck/design_system/components/characters/sdeck_disband_pose.dart';
import 'package:socialdeck/design_system/themes/sdeck_app_theme.dart';

void main() {
  testWidgets('Disband pose paints', (tester) async {
    tester.view.physicalSize = const Size(560, 360);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        theme: SDeckAppTheme.light,
        home: const Scaffold(
          // Figma canvas grey, to compare against the design screenshot.
          backgroundColor: Color(0xFFDEDEDE),
          body: Center(
            child: SizedBox(
              width: SDeckDisbandPose.width * 4,
              height: SDeckDisbandPose.height * 4,
              child: FittedBox(child: SDeckDisbandPose()),
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    await expectLater(
      find.byType(Scaffold),
      matchesGoldenFile('goldens/disband_pose.png'),
    );
  });
}
