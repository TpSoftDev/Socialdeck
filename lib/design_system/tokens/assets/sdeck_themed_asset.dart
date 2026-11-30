/*-------------------------- sdeck_themed_asset.dart -------------------------*/
// Core value object for Light Mode (LM) and Dark Mode (DM) raster assets.
// Mirrors the SDeckIcon token pattern: pure const path data with brightness
// resolution driven by ThemeMode.system -> SDeckAppTheme.light / .dark.
//
// Usage:
//   const asset = SDeckThemedAsset(
//     light: 'assets/Party/Game Code LM.png',
//     dark: 'assets/Party/Game Code DM.png',
//   );
//   SDeckVisualPlaceholder(asset: asset)
/*--------------------------------------------------------------------------*/

import 'package:flutter/material.dart';

//============================ SDeckThemedAsset ==============================//
/// Immutable reference to a Light Mode / Dark Mode asset pair or a single
/// artwork intentionally shared across both themes.
class SDeckThemedAsset {
  /// Standard themed pair with distinct Light Mode and Dark Mode PNGs.
  const SDeckThemedAsset({
    required this.light,
    required String this.dark,
  }) : isPendingDark = false;

  /// Single artwork intentionally shared across both Light and Dark modes
  /// (for example, exports suffixed with `LM&DM.png`).
  const SDeckThemedAsset.shared(String path)
      : light = path,
        dark = null,
        isPendingDark = false;

  /// Temporary light-only entry when a Dark Mode export has not landed yet.
  /// Falls back to [light] at runtime while staying searchable in audits.
  const SDeckThemedAsset.pendingDark(String path)
      : light = path,
        dark = null,
        isPendingDark = true;

  /// Asset path used in Light Mode (and as fallback when [dark] is null).
  final String light;

  /// Asset path used in Dark Mode, or null when shared / pending dark export.
  final String? dark;

  /// True when [dark] is null only because a Dark Mode export is still pending.
  final bool isPendingDark;

  /// Resolves the asset path for an explicit [Brightness].
  String resolve(Brightness brightness) =>
      brightness == Brightness.dark ? (dark ?? light) : light;

  /// Resolves the asset path using `Theme.of(context).brightness`.
  String resolveFor(BuildContext context) =>
      resolve(Theme.of(context).brightness);

  /// All distinct disk paths referenced by this token (used by integrity tests).
  List<String> get paths => dark == null ? <String>[light] : <String>[light, dark!];
}
