import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:socialdeck/design_system/index.dart';

/// Non-themed sample avatars and alternate variants in `assets/Party/` that are
/// intentionally excluded from [SDeckPartyAssets.all].
const Set<String> _partyNonRegistryAllowlist = <String>{
  'assets/Party/playerCard.png',
  'assets/Party/playerCard-1.png',
  'assets/Party/playerCard 1.png',
  'assets/Party/playerCard 2.png',
  'assets/Party/playerCard 3.png',
  'assets/Party/playerCard 4.png',
  'assets/Party/playerCard 5.png',
  'assets/Party/playerCard 6.png',
  'assets/Party/playerCardLarge1.png',
  'assets/Party/playerCardLarge2.png',
  'assets/Party/Unhinged NSFW LM.png',
  'assets/Party/Unhinged NSFW DM.png',
};

void main() {
  group('SDeckThemedAsset resolution', () {
    test('resolves LM in light mode and DM in dark mode', () {
      expect(
        SDeckPartyAssets.gameCode.resolve(Brightness.light),
        equals('assets/Party/Game Code LM.png'),
      );
      expect(
        SDeckPartyAssets.gameCode.resolve(Brightness.dark),
        equals('assets/Party/Game Code DM.png'),
      );
      expect(
        SDeckPartyAssets.pickSevenCards.resolve(Brightness.light),
        equals('assets/Party/pickSevenCardsStaticLM.png'),
      );
      expect(
        SDeckPartyAssets.pickSevenCards.resolve(Brightness.dark),
        equals('assets/Party/pickSevenCardsStaticDM.png'),
      );
    });

    test('resolves shared and pendingDark assets to light path in both modes', () {
      expect(
        SDeckPartyAssets.imReady.resolve(Brightness.light),
        equals('assets/Party/Im Ready LM&DM.png'),
      );
      expect(
        SDeckPartyAssets.imReady.resolve(Brightness.dark),
        equals('assets/Party/Im Ready LM&DM.png'),
      );
      expect(SDeckPartyAssets.imReady.isPendingDark, isFalse);

      const pending = SDeckThemedAsset.pendingDark(
        'assets/Promptd/Leaderboards Round 1 LM.png',
      );
      expect(pending.resolve(Brightness.dark), equals(pending.light));
      expect(pending.isPendingDark, isTrue);
    });
  });

  group('SDeckPartyAssets disk & pubspec integrity', () {
    test('contains all 34 Party artworks and every declared path exists on disk', () {
      expect(SDeckPartyAssets.all.length, equals(34));

      final missing = <String>[];
      for (final asset in SDeckPartyAssets.all) {
        for (final path in asset.paths) {
          if (!File(path).existsSync()) {
            missing.add(path);
          }
        }
      }

      expect(
        missing,
        isEmpty,
        reason: 'Missing asset files on disk:\n${missing.join('\n')}',
      );
    });

    test('pubspec.yaml registers the themed asset folders', () {
      final pubspec = File('pubspec.yaml').readAsStringSync();
      for (final folder in const <String>[
        '- assets/Home/',
        '- assets/Party/',
        '- assets/Promptd/',
        '- assets/Decks/',
        '- assets/Social/',
      ]) {
        expect(
          pubspec.contains(folder),
          isTrue,
          reason: 'Expected "$folder" to be declared in pubspec.yaml',
        );
      }
    });

    test('flags orphaned PNGs in assets/Party/', () {
      final registeredPaths = <String>{
        for (final asset in SDeckPartyAssets.all) ...asset.paths,
        ..._partyNonRegistryAllowlist,
      };

      final partyDir = Directory('assets/Party');
      expect(partyDir.existsSync(), isTrue);

      final orphans = <String>[];
      for (final entity in partyDir.listSync()) {
        if (entity is! File) continue;
        final normalized = entity.path.replaceAll('\\', '/');
        if (!normalized.toLowerCase().endsWith('.png')) continue;
        if (!registeredPaths.contains(normalized)) {
          orphans.add(normalized);
        }
      }
      orphans.sort();

      expect(
        orphans,
        isEmpty,
        reason:
            'Orphaned PNG(s) found in assets/Party/ not referenced by '
            'SDeckPartyAssets.all or _partyNonRegistryAllowlist:\n'
            '${orphans.join('\n')}',
      );
    });
  });

  group('SDeckPromptdAssets disk integrity', () {
    test('contains the wired Prompt\'d art and every declared path exists on disk', () {
      expect(SDeckPromptdAssets.all.length, equals(23));

      final missing = <String>[];
      for (final asset in SDeckPromptdAssets.all) {
        for (final path in asset.paths) {
          if (!File(path).existsSync()) {
            missing.add(path);
          }
        }
      }

      expect(
        missing,
        isEmpty,
        reason: 'Missing Prompt\'d asset files on disk:\n${missing.join('\n')}',
      );
    });
  });

  group('SDeckSocialAssets disk integrity', () {
    test('contains the wired Social art and every declared path exists on disk', () {
      expect(SDeckSocialAssets.all.length, equals(4));

      final missing = <String>[];
      for (final asset in SDeckSocialAssets.all) {
        for (final path in asset.paths) {
          if (!File(path).existsSync()) {
            missing.add(path);
          }
        }
      }

      expect(
        missing,
        isEmpty,
        reason: 'Missing Social asset files on disk:\n${missing.join('\n')}',
      );
    });
  });

  group('SDeckDecksAssets disk integrity', () {
    test('contains the wired Decks art and every declared path exists on disk', () {
      expect(SDeckDecksAssets.all.length, equals(4));

      final missing = <String>[];
      for (final asset in SDeckDecksAssets.all) {
        for (final path in asset.paths) {
          if (!File(path).existsSync()) {
            missing.add(path);
          }
        }
      }

      expect(
        missing,
        isEmpty,
        reason: 'Missing Decks asset files on disk:\n${missing.join('\n')}',
      );
    });
  });

  group('SDeckOnboardingAssets disk integrity', () {
    test('contains the wired Onboarding art and every declared path exists on disk', () {
      expect(SDeckOnboardingAssets.all.length, equals(7));

      final missing = <String>[];
      for (final asset in SDeckOnboardingAssets.all) {
        for (final path in asset.paths) {
          if (!File(path).existsSync()) {
            missing.add(path);
          }
        }
      }

      expect(
        missing,
        isEmpty,
        reason: 'Missing Onboarding asset files on disk:\n${missing.join('\n')}',
      );
    });
  });

  group('SDeckHomeAssets disk integrity', () {
    test('contains the 6 Home pairs and every declared path exists on disk', () {
      expect(SDeckHomeAssets.all.length, equals(6));

      final missing = <String>[];
      for (final asset in SDeckHomeAssets.all) {
        for (final path in asset.paths) {
          if (!File(path).existsSync()) {
            missing.add(path);
          }
        }
      }

      expect(
        missing,
        isEmpty,
        reason: 'Missing Home asset files on disk:\n${missing.join('\n')}',
      );
    });
  });

  group('SDeckVisualPlaceholder widget', () {
    String? readRenderedAssetPath(WidgetTester tester) {
      final container = tester.widget<Container>(find.byType(Container));
      final decoration = container.decoration as BoxDecoration?;
      final provider = decoration?.image?.image;
      return provider is AssetImage ? provider.assetName : null;
    }

    testWidgets('defaults to checkeredBackground when asset is null', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: SDeckAppTheme.light,
          home: const Scaffold(body: SDeckVisualPlaceholder()),
        ),
      );

      expect(readRenderedAssetPath(tester), equals(SDeckIcon.checkeredBackground));
    });

    testWidgets('uses LM asset in light theme and DM asset in dark theme', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: SDeckAppTheme.light,
          home: const Scaffold(
            body: SDeckVisualPlaceholder(asset: SDeckPartyAssets.gameCode),
          ),
        ),
      );
      expect(
        readRenderedAssetPath(tester),
        equals('assets/Party/Game Code LM.png'),
      );

      await tester.pumpWidget(
        MaterialApp(
          theme: SDeckAppTheme.dark,
          darkTheme: SDeckAppTheme.dark,
          themeMode: ThemeMode.dark,
          themeAnimationStyle: AnimationStyle.noAnimation,
          home: const Scaffold(
            body: SDeckVisualPlaceholder(asset: SDeckPartyAssets.gameCode),
          ),
        ),
      );
      expect(
        readRenderedAssetPath(tester),
        equals('assets/Party/Game Code DM.png'),
      );
    });

    testWidgets('uses shared LM&DM asset in both light and dark themes', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: SDeckAppTheme.dark,
          home: const Scaffold(
            body: SDeckVisualPlaceholder(asset: SDeckPartyAssets.imReady),
          ),
        ),
      );
      expect(
        readRenderedAssetPath(tester),
        equals('assets/Party/Im Ready LM&DM.png'),
      );
    });
  });
}
