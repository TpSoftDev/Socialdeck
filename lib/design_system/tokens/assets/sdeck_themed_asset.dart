/*-------------------------- sdeck_themed_asset.dart -------------------------*/
// Core value object for Light Mode (LM) and Dark Mode (DM) raster assets.
// Mirrors the SDeckIcon token pattern: pure const path data with brightness
// resolution driven by ThemeMode.system -> SDeckAppTheme.light / .dark.
//
// Each token also carries the Figma frame for that picture. Screens pass the
// token only. SDeckVisualPlaceholder locks the box to [frameWidth] / [frameHeight]
// and paints with [alignment], so a 4:1 banner, a 370×84 row, and a 370×128
// lobby card do not need their own BoxFit.
//
// Usage:
//   SDeckVisualPlaceholder(asset: SDeckPartyAssets.gameCode)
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
    this.frameWidth,
    this.frameHeight,
    this.alignment = Alignment.center,
  }) : isPendingDark = false;

  /// Single artwork intentionally shared across both Light and Dark modes
  /// (for example, exports suffixed with `LM&DM.png`).
  const SDeckThemedAsset.shared(
    String path, {
    this.frameWidth,
    this.frameHeight,
    this.alignment = Alignment.center,
  }) : light = path,
       dark = null,
       isPendingDark = false;

  /// Temporary light-only entry when a Dark Mode export has not landed yet.
  /// Falls back to [light] at runtime while staying searchable in audits.
  const SDeckThemedAsset.pendingDark(
    String path, {
    this.frameWidth,
    this.frameHeight,
    this.alignment = Alignment.center,
  }) : light = path,
       dark = null,
       isPendingDark = true;

  /// Asset path used in Light Mode (and as fallback when [dark] is null).
  final String light;

  /// Asset path used in Dark Mode, or null when shared / pending dark export.
  final String? dark;

  /// True when [dark] is null only because a Dark Mode export is still pending.
  final bool isPendingDark;

  /// Figma frame width for this picture, in the same units as [frameHeight].
  /// Null until the artwork has a known frame.
  final double? frameWidth;

  /// Figma frame height for this picture. Together with [frameWidth] this is
  /// the box every screen uses, so the picture is not refit per call site.
  final double? frameHeight;

  /// Where the artwork sits in that frame. [Alignment.centerRight] keeps a
  /// right-side character against the card edge. Centered art stays centered.
  final Alignment alignment;

  /// True when this token knows the Figma frame it was drawn for.
  bool get hasFrame =>
      frameWidth != null &&
      frameHeight != null &&
      frameWidth! > 0 &&
      frameHeight! > 0;

  /// [frameWidth] / [frameHeight], or 1 when the frame has not been set.
  double get aspectRatio {
    if (!hasFrame) return 1;
    return frameWidth! / frameHeight!;
  }

  /// Resolves the asset path for an explicit [Brightness].
  String resolve(Brightness brightness) =>
      brightness == Brightness.dark ? (dark ?? light) : light;

  /// Resolves the asset path using `Theme.of(context).brightness`.
  String resolveFor(BuildContext context) =>
      resolve(Theme.of(context).brightness);

  /// All distinct disk paths referenced by this token (used by integrity tests).
  List<String> get paths => dark == null ? <String>[light] : <String>[light, dark!];
}
