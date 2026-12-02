import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:socialdeck/design_system/index.dart';
import 'package:socialdeck/features/party/party.dart';
import 'package:socialdeck/features/party/presentation/party_home_controls.dart';
import 'package:socialdeck/features/party/presentation/party_lobby_page.dart';
import 'package:socialdeck/shared/providers/auth_state_provider.dart';
import 'firebase_party_repository_test.dart' show TestUser;
import 'party_wiring_test.dart' as fixtures;

void main() {
  for (final home in [true, false]) {
    testWidgets(
      '${home ? 'Home' : 'Return to Game'} retries a retained failed lobby listener',
      (tester) async {
        var attempts = 0;
        final container = ProviderContainer(
          overrides: [
            currentUserProvider.overrideWithValue(TestUser('host')),
            partyRepositoryProvider.overrideWithValue(fixtures.UiRepository()),
            activePartyIdProvider.overrideWith((ref) => Stream.value('123456')),
            partyInvitationsProvider.overrideWith((ref) => Stream.value([])),
            partyHandProvider(
              '123456',
            ).overrideWith((ref) => Stream.value(null)),
            partyEventsProvider(
              '123456',
            ).overrideWith((ref) => Stream.value([])),
            partyByIdProvider('123456').overrideWith((ref) {
              attempts++;
              return attempts == 1
                  ? Stream.error(const PartyFailure(PartyError.network))
                  : Stream.value(fixtures.lobby());
            }),
          ],
        );
        addTearDown(container.dispose);
        // Another mounted page can keep the failed family instance alive.
        final retained = container.listen(
          partyByIdProvider('123456'),
          (_, __) {},
        );
        addTearDown(retained.close);
        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: MaterialApp(
              theme: SDeckAppTheme.dark,
              home:
                  home
                      ? const Scaffold(
                        body: SingleChildScrollView(child: PartyHomeControls()),
                      )
                      : const PartySessionPage(),
            ),
          ),
        );
        await tester.pumpAndSettle();
        // Let the error toast dismiss before interacting with the retry control.
        await tester.pump(SDeckMotionDuration.wait);
        await tester.pumpAndSettle();
        await tester.tap(find.text(home ? 'Retry party connection' : 'Retry'));
        await tester.pumpAndSettle();
        expect(attempts, 2);
        expect(
          find.text('Could not connect. Check your connection and retry.'),
          findsNothing,
        );
        await tester.pumpWidget(const SizedBox.shrink());
      },
    );
  }
}
