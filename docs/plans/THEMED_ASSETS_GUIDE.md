# Socialdeck Themed Assets (`LM` / `DM`) — Front-End Engineering Guide & Implementation Plan

> **Audience:** Front-end engineers implementing Light Mode (`LM`) and Dark Mode (`DM`) PNG artwork across Party, Prompt'd, Decks, Social, Onboarding, and future feature modules.  
> **Status:** Design & Implementation Specification (no Dart implementation committed yet).

---

## 1. Overview & Architecture

Socialdeck switches between light and dark themes automatically via `MaterialApp.router(themeMode: ThemeMode.system, theme: SDeckAppTheme.light, darkTheme: SDeckAppTheme.dark)` in `lib/main.dart`. Inside `lib/design_system/themes/sdeck_app_theme.dart`, `_buildTheme(Brightness brightness)` sets `ThemeData(brightness: brightness, ...)` so `Theme.of(context).brightness` accurately reflects the active OS appearance everywhere in the widget tree.

To replace checkered placeholders with `LM` and `DM` PNGs without duplicating `isDark ? ... : ...` logic across screens — and without bloating `SDeckAppTheme` with feature-specific `ThemeExtension` fields — the design system uses a **three-layer architecture** mirroring the existing `SDeckIcon` + `SDeckIcons` split:

| Layer | Location | Responsibility | Changes when a new module is added? |
|---|---|---|---|
| **1. Core Token** | `lib/design_system/tokens/assets/sdeck_themed_asset.dart` | Immutable `SDeckThemedAsset` pair (`light`, optional `dark`) + brightness resolution | **Never** |
| **2. Per-Module Registry** | `lib/design_system/tokens/assets/<module>_assets.dart` (or feature-local) | Maps semantic token names (e.g., `SDeckPartyAssets.gameCode`) to exact `LM`/`DM` file paths | **Add one file for the new module** |
| **3. Display Widget** | `lib/design_system/components/placeholders/sdeck_visual_placeholder.dart` | Optional `SDeckThemedAsset? asset` parameter; reads `Theme.of(context).brightness` and loads the matching PNG (or falls back to `checkeredBackground` when `null`) | **Never** |

```text
ThemeMode.system ──► SDeckAppTheme.light / .dark ──► Theme.of(context).brightness
                                                                │
SDeckThemedAsset ──► SDeckPartyAssets.gameCode ──► SDeckVisualPlaceholder(asset: ...)
  (Layer 1)               (Layer 2)                             │
                                          ┌─────────────────────┼─────────────────────┐
                                          ▼                     ▼                     ▼
                                   asset == null         Brightness.light      Brightness.dark
                                          │                     │                     │
                                 checkered-background     Game Code LM.png     Game Code DM.png
```

---

## 2. Core API Specification

### 2.1 Layer 1: `SDeckThemedAsset` Token

**Target file:** `lib/design_system/tokens/assets/sdeck_themed_asset.dart` (re-exported via `lib/design_system/tokens/assets/index.dart` → `lib/design_system/tokens/index.dart` → `lib/design_system/index.dart`).

```dart
import 'package:flutter/material.dart';

/// Immutable reference to a themed raster asset pair (Light Mode / Dark Mode)
/// or a single artwork shared across both themes.
class SDeckThemedAsset {
  /// Standard pair with distinct Light Mode and Dark Mode PNGs.
  const SDeckThemedAsset({
    required this.light,
    required String this.dark,
  }) : isPendingDark = false;

  /// Single artwork intentionally shared across both Light and Dark modes
  /// (e.g., Figma exports suffixed with `LM&DM.png`).
  const SDeckThemedAsset.shared(String path)
      : light = path,
        dark = null,
        isPendingDark = false;

  /// Temporary light-only entry when the Dark Mode export has not landed yet.
  /// Falls back to [light] at runtime while remaining searchable in audits.
  const SDeckThemedAsset.pendingDark(String path)
      : light = path,
        dark = null,
        isPendingDark = true;

  final String light;
  final String? dark;
  final bool isPendingDark;

  /// Resolves the asset path for an explicit [Brightness].
  String resolve(Brightness brightness) =>
      brightness == Brightness.dark ? (dark ?? light) : light;

  /// Convenience resolver for slots that require a `String` path (e.g. `ReadyPhaseView`).
  String resolveFor(BuildContext context) =>
      resolve(Theme.of(context).brightness);

  /// All distinct disk paths referenced by this token (used by integrity tests).
  List<String> get paths => dark == null ? [light] : [light, dark!];
}
```

**Why three constructors?**
- `SDeckThemedAsset(light: ..., dark: ...)` enforces providing both paths for normal pairs.
- `.shared(path)` explicitly documents intentional single-file `LM&DM` assets (`Im Ready LM&DM.png`, `Prompts Complete LM&DM.png`).
- `.pendingDark(path)` makes missing dark exports (`Leaderboards Round 1`, `Leaderboards Round 2`, `Final Tournament Tutorial`) visible in code review and tests instead of silently falling back forever.

---

### 2.2 Layer 3: Enhanced `SDeckVisualPlaceholder` (Backwards-Compatible)

**Target file:** `lib/design_system/components/placeholders/sdeck_visual_placeholder.dart`

Adding `this.asset` and `this.fit = BoxFit.cover` preserves **100% backwards compatibility** across all 36 existing call sites:

```dart
class SDeckVisualPlaceholder extends StatelessWidget {
  const SDeckVisualPlaceholder({
    super.key,
    this.width,
    this.height,
    this.borderRadius,
    this.asset,
    this.fit = BoxFit.cover,
  });

  final double? width;
  final double? height;
  final BorderRadius? borderRadius;

  /// Optional themed artwork. When null, renders the default checkered placeholder.
  /// When set, automatically resolves the LM or DM asset from Theme.of(context).brightness.
  final SDeckThemedAsset? asset;

  /// Image fit mode when rendering [asset] or the checkered fallback.
  final BoxFit fit;

  static double heightForGridRow(
    BuildContext context, {
    double horizontalMargin = SDeckSpace.margin16,
    int columnCount = 4,
  }) {
    final w = MediaQuery.sizeOf(context).width - (2 * horizontalMargin);
    return w / columnCount;
  }

  @override
  Widget build(BuildContext context) {
    final String assetPath =
        asset?.resolveFor(context) ?? SDeckIcon.checkeredBackground;

    return Container(
      width: width ?? double.infinity,
      height: height ?? double.infinity,
      decoration: BoxDecoration(
        borderRadius:
            borderRadius ?? BorderRadius.circular(SDeckRadius.borderRadius16),
        color: context.semantic.surfaceVariant,
        image: DecorationImage(
          image: AssetImage(assetPath),
          fit: fit,
        ),
      ),
    );
  }
}
```

---

### 2.3 Concrete Usage Patterns

#### 1. Direct placeholder replacement
```dart
// Invite Sheet — Game Code background (sdeck_friend_sheet.dart)
Positioned.fill(
  child: SDeckVisualPlaceholder(
    asset: SDeckPartyAssets.gameCode,
    borderRadius: radius,
  ),
)
```

#### 2. Shared scaffold or loop passing dynamic tokens
```dart
// Custom AI Setup — 1 shared scaffold driving 4 different LM/DM hero pairs
class _PromptCustomSetupScaffold extends StatelessWidget {
  const _PromptCustomSetupScaffold({
    required this.heroAsset,
    required this.question,
    required this.child,
  });

  final SDeckThemedAsset heroAsset;
  ...
  // Inside build():
  AspectRatio(
    aspectRatio: 370 / 185,
    child: SDeckVisualPlaceholder(asset: heroAsset),
  )
}
```

#### 3. Dialogs (`SDeckDialog`, `SDeckInputDialog`, `SDeckStepDialog`)
```dart
SDeckDialog(
  title: 'Wait!',
  description: 'Are you sure you want to disband your party? '
      'This will kick everyone from your party.',
  content: const SDeckVisualPlaceholder(
    asset: SDeckPartyAssets.disbandGame,
    borderRadius: BorderRadius.zero,
  ),
  ...
)
```
> **Design-system cleanup:** Update `SDeckDialog`, `SDeckStepDialog`, and `SDeckInputDialog` so their default `content == null` fallback renders `const SDeckVisualPlaceholder(borderRadius: BorderRadius.zero)` instead of the hardcoded `Color(0xFFD3D3D3)` `DecoratedBox`.

#### 4. Target cards (`SDeckImageTarget`, `SDeckSelectionTargetCard`, `SDeckCarouselCard`)
```dart
SDeckImageTarget(
  title: 'Pick 7 Cards',
  description: 'Choose from one or many decks.',
  background: const SDeckVisualPlaceholder(
    asset: SDeckPartyAssets.pickSevenCards,
    borderRadius: BorderRadius.zero,
  ),
  onTap: onPickCards,
)
```

#### 5. Legacy `String? imagePath` slots (e.g., `ReadyPhaseView`, `SDeckGameAdPopup`)
```dart
ReadyPhaseView(
  readyCount: readyCount,
  playerCount: playerCount,
  imagePath: SDeckPartyAssets.imReady.resolveFor(context),
)
```
*(Or migrate `imagePath` to `SDeckThemedAsset? asset` during module rollout.)*

---

## 3. Shared-Asset Rule (Cross-Module Deduplication)

### The Rule
> **If an artwork appears in 2 or more feature modules, it belongs in `SDeckSharedAssets` (`assets/Shared/`) — never duplicated across feature folders.**

### Existing Duplication to Resolve
Currently, all **12 `View Profile` banner PNGs** (6 colors × `LM`/`DM`) are duplicated identically in both `assets/Party/` and `assets/Social/`:
- `Bright Coral View Profile LM/DM.png`
- `Lavender View Profile LM/DM.png`
- `Mint Green View Profile LM/DM.png`
- `Sky Blue View Profile LM/DM.png`
- `Tangerine View Profile LM/DM.png`
- `Vibrant Yellow View Profile LM/DM.png`

**Action:** Move one canonical copy of these 12 PNGs into `assets/Shared/` (registered in `pubspec.yaml`), delete the duplicate copies from `assets/Party/` and `assets/Social/`, and expose them via `SDeckSharedAssets` (with a color-keyed lookup helper like `SDeckSharedAssets.viewProfile(ProfileBannerColor color)`).

---

## 4. `SDeckPartyAssets` Complete Registry Map (33 Artworks)

Every themed artwork visible in Figma (`Socialdeck - Party` → `↳ 🌟 Polished`) maps cleanly into `SDeckPartyAssets` (27 Party-specific artworks) + `SDeckSharedAssets` (6 `View Profile` color pairs) = **33 unique themed artworks** (31 `LM`/`DM` pairs + 2 shared `LM&DM` files = 64 PNGs).

| Section | Token Name | Light Mode File | Dark Mode File | Notes |
|---|---|---|---|---|
| **Lobby & Invite** | `SDeckPartyAssets.gameCode` | `assets/Party/Game Code LM.png` | `assets/Party/Game Code DM.png` | Invite sheet 6-digit banner |
| **Lobby & Invite** | `SDeckPartyAssets.pickSevenCards` | `assets/Party/pickSevenCardsStaticLM.png` | `assets/Party/pickSevenCardsStaticDM.png` | **Quirk:** no space before `LM`/`DM` |
| **Lobby & Invite** | `SDeckPartyAssets.imReady` | `assets/Party/Im Ready LM&DM.png` | *(shared `.shared`)* | Single `LM&DM` file |
| **Card Pick (Lobby Large)** | `SDeckPartyAssets.singleDeckLarge` | `assets/Party/Single Deck Large LM.png` | `assets/Party/Single Deck Large DM.png` | Lobby picked card banner |
| **Card Pick (Lobby Large)** | `SDeckPartyAssets.freeToChooseLarge` | `assets/Party/Free to Choose Large LM.png` | `assets/Party/Free to Choose Large DM.png` | Lobby picked card banner |
| **Card Pick (Lobby Large)** | `SDeckPartyAssets.cameraRollLarge` | `assets/Party/Camera Roll Large LM.png` | `assets/Party/Camera Roll Large DM.png` | Lobby picked card banner |
| **Card Pick (Sheet Compact)** | `SDeckPartyAssets.singleDeck` | `assets/Party/Single Deck LM.png` | `assets/Party/Single Deck DM.png` | Pick/Change Cards sheet row |
| **Card Pick (Sheet Compact)** | `SDeckPartyAssets.freeToChoose` | `assets/Party/Free to Choose LM.png` | `assets/Party/Free to Choose DM.png` | Pick/Change Cards sheet row |
| **Card Pick (Sheet Compact)** | `SDeckPartyAssets.cameraRoll` | `assets/Party/Camera Roll LM.png` | `assets/Party/Camera Roll DM.png` | Pick/Change Cards sheet row |
| **Game Library** | `SDeckPartyAssets.promptdPreview` | `assets/Party/Prompt'd Preview LM.png` | `assets/Party/Prompt'd Preview DM.png` | Open Beta game card |
| **Game Library** | `SDeckPartyAssets.gamesComingSoon` | `assets/Party/Games Coming Soon LM.png` | `assets/Party/Games Coming Soon DM.png` | Coming soon hero |
| **Play Prompt'd Sheet** | `SDeckPartyAssets.normalFunny` | `assets/Party/Normal Funny LM.png` | `assets/Party/Normal Funny DM.png` | Normal mode option |
| **Play Prompt'd Sheet** | `SDeckPartyAssets.customAi` | `assets/Party/Custom AI LM.png` | `assets/Party/Custom AI DM.png` | Custom AI option |
| **Custom AI Setup Heroes** | `SDeckPartyAssets.playingWith` | `assets/Party/Playing With LM.png` | `assets/Party/Playing With DM.png` | Step 1 hero |
| **Custom AI Setup Heroes** | `SDeckPartyAssets.topics` | `assets/Party/Topics LM.png` | `assets/Party/Topics DM.png` | Step 2 hero |
| **Custom AI Setup Heroes** | `SDeckPartyAssets.howFar` | `assets/Party/How Far LM.png` | `assets/Party/How Far DM.png` | Step 3 hero |
| **Custom AI Setup Heroes** | `SDeckPartyAssets.exampleLook` | `assets/Party/Example Look LM.png` | `assets/Party/Example Look DM.png` | Example review screens |
| **Custom AI Spice Cards** | `SDeckPartyAssets.lightTakeSfw` | `assets/Party/Light Take SFW LM.png` | `assets/Party/Light Take SFW DM.png` | `Chill (SFW)` card |
| **Custom AI Spice Cards** | `SDeckPartyAssets.normalTake` | `assets/Party/Normal Take LM.png` | `assets/Party/Normal Take DM.png` | `Normal` card |
| **Custom AI Spice Cards** | `SDeckPartyAssets.unhingedTakeNsfw` | `assets/Party/Unhinged Take NSFW LM.png` | `assets/Party/Unhinged Take NSFW DM.png` | `Unhinged (NSFW)` card *(see `Unhinged NSFW LM/DM.png` alternate)* |
| **Custom AI Status** | `SDeckPartyAssets.generatingPrompts` | `assets/Party/Generating Prompts LM.png` | `assets/Party/Generating Prompts DM.png` | Generating status |
| **Custom AI Status** | `SDeckPartyAssets.finalizing` | `assets/Party/Finalizing LM.png` | `assets/Party/Finalizing DM.png` | Finalizing status |
| **Custom AI Status** | `SDeckPartyAssets.promptsComplete` | `assets/Party/Prompts Complete LM&DM.png` | *(shared `.shared`)* | Single `LM&DM` file |
| **Dialogs** | `SDeckPartyAssets.leaveGame` | `assets/Party/Leave Game LM.png` | `assets/Party/Leave Game DM.png` | Leave Party modal |
| **Dialogs** | `SDeckPartyAssets.disbandGame` | `assets/Party/Disband Game LM.png` | `assets/Party/Disband Game DM.png` | Disband Party modal |
| **Dialogs** | `SDeckPartyAssets.kickPlayer` | `assets/Party/Kick Player LM.png` | `assets/Party/Kick Player DM.png` | Kick Player modal *(delete orphan duplicate `Kick Player.png`)* |
| **Dialogs** | `SDeckPartyAssets.changeName` | `assets/Party/Change Name LM.png` | `assets/Party/Change Name DM.png` | Change Name input dialog |
| **Profile Banners (Shared)** | `SDeckSharedAssets.viewProfile*` *(×6 colors)* | `assets/Shared/<Color> View Profile LM.png` | `assets/Shared/<Color> View Profile DM.png` | Shared across Party & Social |

> **Non-themed files in `assets/Party/` (excluded from `SDeckPartyAssets`):** `playerCard.png`, `playerCard-1.png`, `playerCard 1–6.png`, `playerCardLarge1–2.png` (sample user avatar photos, not themed UI illustrations), plus `Kick Player.png` (duplicate of `Kick Player DM.png` — remove during cleanup) and `Unhinged NSFW LM/DM.png` (verify with design whether needed for Safe Mode disabled state or removable).

---

## 5. Handling Filename Quirks Across All Four Asset Folders

Because paths are declared explicitly in registries rather than assembled by string concatenation, irregular filenames never break call sites. Still, clean up broken filenames before registering each module:

| Folder | File on Disk | Quirk | Recommended Handling |
|---|---|---|---|
| `assets/Party/` | `pickSevenCardsStaticLM.png` / `pickSevenCardsStaticDM.png` | No space before `LM`/`DM`, camelCase | Works as-is in `SDeckPartyAssets.pickSevenCards` (or rename to `Pick Seven Cards LM/DM.png` for consistency) |
| `assets/Party/` | `Im Ready LM&DM.png`, `Prompts Complete LM&DM.png` | Single shared file for both modes | Declare with `SDeckThemedAsset.shared(...)` |
| `assets/Party/` | `Kick Player.png` | Duplicate of `Kick Player DM.png` | Delete duplicate file |
| `assets/Decks/` | `Quick Pics LM-1.png` | Actually the **Dark Mode** image misnamed `LM-1` | Rename to `Quick Pics DM.png` before registering `SDeckDecksAssets` |
| `assets/Promptd/` | `Leaderboards Final LM-1.png` | Actually the **Dark Mode** image misnamed `LM-1` | Rename to `Leaderboards Final DM.png` |
| `assets/Promptd/` | `Round 3 Tounament LM/DM.png` | Missing `r` in `Tournament` | Rename to `Round 3 Tournament LM/DM.png` |
| `assets/Promptd/` | `Leaderboards Round 1 LM.png`, `Leaderboards Round 2 LM.png`, `Final Tournament Tutorial LM.png` | Missing Dark Mode export | Register with `SDeckThemedAsset.pendingDark(...)` until DM PNGs arrive |
| `assets/Promptd/` | `Voting Time LM/DM.png`, `Card Reveal LM/DM.png` | Duplicates of `Voting Time 1` and `Card Reveal 1` | Verify & remove unused duplicate pair |
| `assets/Social/` | `Decline Friend DMpng.png` | Missing dot before `png` (`DMpng.png`) | Rename to `Decline Friend DM.png` before registering `SDeckSocialAssets` |

**Standard export convention for all future Figma assets:**
- Paired assets: `<Asset Name> LM.png` and `<Asset Name> DM.png`
- Mode-independent assets: `<Asset Name> LM&DM.png`

---

## 6. Step-by-Step Guide: Adopting This in a New Module

When adding LM/DM PNGs for **Prompt'd**, **Decks**, **Social**, **Onboarding**, or any future game:

1. **Audit & normalize filenames** in `assets/<Module>/` (verify LM vs DM visually, remove duplicates, move cross-module art to `assets/Shared/`).
2. **Register the folder in `pubspec.yaml`** under `flutter.assets`:
   ```yaml
   flutter:
     assets:
       - assets/Shared/
       - assets/Party/
       - assets/Promptd/
       - assets/Decks/
       - assets/Social/
   ```
3. **Create the module registry** (e.g., `lib/design_system/tokens/assets/promptd_assets.dart`):
   - Group constants by Figma section comments.
   - Use `SDeckThemedAsset(...)`, `.shared(...)`, or `.pendingDark(...)`.
   - Include `static const List<SDeckThemedAsset> all = [...]` so the guardrail test validates it automatically.
4. **Export the registry** from `lib/design_system/tokens/assets/index.dart`.
5. **Register `all` in the guardrail unit test** (`test/design_system/themed_assets_test.dart`).
6. **Wire screens** by passing `asset: SDeck<Module>Assets.<token>` into `SDeckVisualPlaceholder(...)` (or `SDeckDialog.content` / `SDeckImageTarget.background`).
7. **Verify both modes** using the OS Light/Dark appearance switcher (`ThemeMode.system`) and run `flutter test test/design_system/themed_assets_test.dart`.

---

## 7. Guardrail Unit Test Specification

**Target file:** `test/design_system/themed_assets_test.dart`

Every registry exposes `static const List<SDeckThemedAsset> all`. The unit test enforces three invariants in CI / local runs without booting a device:

1. **No broken paths:** Every `light` and `dark` path in `all` exists on disk (`File(path).existsSync() == true`).
2. **No unregistered folders:** Every parent folder (`assets/Party/`, `assets/Shared/`, etc.) is declared under `flutter.assets` in `pubspec.yaml`.
3. **No orphaned/unreferenced PNGs:** Every `.png` file inside a registered themed folder is either referenced in `all` or explicitly listed in a small `ignoredNonThemedAssets` allowlist (e.g., sample `playerCard*` files), immediately catching duplicate exports like `Kick Player.png` or forgotten PNGs.
4. **Brightness resolution check:** Unit-tests `resolve(Brightness.light)` → `light`, `resolve(Brightness.dark)` → `dark`, and `.shared` / `.pendingDark` → `light` for both brightnesses.

```dart
// Sketch — test/design_system/themed_assets_test.dart
void main() {
  group('SDeckThemedAsset integrity', () {
    test('every declared asset path exists on disk', () {
      final allTokens = [
        ...SDeckSharedAssets.all,
        ...SDeckPartyAssets.all,
      ];
      for (final token in allTokens) {
        for (final path in token.paths) {
          expect(File(path).existsSync(), isTrue, reason: 'Missing asset: $path');
        }
      }
    });

    test('no orphaned PNGs in registered themed folders', () {
      // Compare Disk PNGs in assets/Party/ and assets/Shared/ against
      // registered paths + explicit sample-avatar allowlist.
    });
  });
}
```

---

## 8. Phased Implementation Plan

### Phase 1 — Core Infrastructure & `pubspec.yaml`
- [ ] Add `lib/design_system/tokens/assets/sdeck_themed_asset.dart` and barrel `index.dart` (exported from `lib/design_system/tokens/index.dart`).
- [ ] Add optional `SDeckThemedAsset? asset` and `BoxFit fit = BoxFit.cover` to `SDeckVisualPlaceholder` (`lib/design_system/components/placeholders/sdeck_visual_placeholder.dart`).
- [ ] Update `SDeckDialog`, `SDeckStepDialog`, and `SDeckInputDialog` default `content == null` fallback from hardcoded `Color(0xFFD3D3D3)` to `const SDeckVisualPlaceholder(borderRadius: BorderRadius.zero)`.
- [ ] Register `- assets/Shared/`, `- assets/Party/`, `- assets/Promptd/`, `- assets/Decks/`, and `- assets/Social/` in `pubspec.yaml`.

### Phase 2 — Shared & Party Registries + Guardrail Test
- [ ] Deduplicate the 12 `View Profile` PNGs into `assets/Shared/` and remove duplicate copies from `assets/Party/` and `assets/Social/`.
- [ ] Remove duplicate `assets/Party/Kick Player.png` and normalize known filename typos across folders (`Quick Pics LM-1`, `Leaderboards Final LM-1`, `Decline Friend DMpng`, `Round 3 Tounament`).
- [ ] Create `SDeckSharedAssets` (`shared_assets.dart`) and `SDeckPartyAssets` (`party_assets.dart`) mapping all 33 Party/shared artworks.
- [ ] Add `test/design_system/themed_assets_test.dart` verifying disk existence, `pubspec.yaml` registration, orphan detection, and brightness resolution.

### Phase 3 — Onboarding & Legacy Placeholder Cleanup
Older Onboarding, Login, and Welcome screens currently bypass `SDeckVisualPlaceholder` via copy-pasted helpers and raw `SDeckIcon.checkeredBackground` references. Migrate these to `SDeckVisualPlaceholder` so they are ready for LM/DM tokens:
- [ ] Replace local `buildVisualPlaceholder(...)` helpers in `welcome_page.dart:130`, `introduce_profile_card.dart:593`, `unable_to_continue.dart:164`, and `sprint2_training/.../invite_friends_page.dart:171`.
- [ ] Replace direct `SDeckIcon.checkeredBackground` usage in `sign_up_email.dart`, `sign_up_password_page.dart`, `sign_up_confirm_password.dart`, `enter_username_page.dart`, `invite_friends_page.dart`, `profile_redirecting.dart`, `login_password_page.dart`, `login_forgot_password_page.dart`, and `party_home_controls.dart` / `prompt_setup_host_page.dart:159`.

### Phase 4 — Figma Screen-by-Screen Rollout (Next Phase)
Once Phases 1–3 are merged, walk through Figma screen by screen to swap placeholders with their tokens:
1. **Party (`Socialdeck - Party` → `↳ 🌟 Polished`):** Wire all 13 code locations (`9 direct + 4 indirect`) across Game Library, Custom AI Setup, Invite Sheet, Pick 7 Cards, Leave/Disband/Kick/Change Name dialogs, Ready View, and Profile Sheet.
2. **Prompt'd:** Create `SDeckPromptdAssets` and wire the 16 `SDeckVisualPlaceholder` slots across introduction, tutorials, rounds, card reveal, voting, leaderboards, and conclusion.
3. **Decks & Social:** Create `SDeckDecksAssets` and `SDeckSocialAssets` and wire deck creation/empty states, Quick Pics, Find Friends, Inbox, and Decline Friend dialogs.
4. **Onboarding & Home:** Add `SDeckOnboardingAssets` as final Figma art exports land.
