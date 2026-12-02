/*----------------------- sdeck_visual_placeholder.dart ---------------------*/
// Figma-style media placeholder: neutral fill with checkered overlay.
// Use [heightForGridRow] when the height should match one row of an N-column grid.
/*--------------------------------------------------------------------------*/

import 'package:flutter/material.dart';

import '../../tokens/index.dart';
import '../../helpers/index.dart';

//--------------------------- SDeckVisualPlaceholder ------------------------//
class SDeckVisualPlaceholder extends StatelessWidget {
  const SDeckVisualPlaceholder({
    super.key,
    this.width,
    this.height,
    this.borderRadius,
    this.asset,
    this.fit = BoxFit.contain,
    this.alignment = Alignment.center,
  });

  /// When null, expands to the maximum width of the parent (e.g. column).
  final double? width;

  /// When null, expands to fill the parent's height constraint.
  /// Wrap with [AspectRatio] or [SizedBox] to control the height responsively.
  final double? height;

  /// Defaults to [SDeckRadius.borderRadius16].
  final BorderRadius? borderRadius;

  /// Optional LM/DM artwork. When null, renders the default checkered placeholder.
  /// When set, resolves the Light or Dark asset from `Theme.of(context).brightness`.
  final SDeckThemedAsset? asset;

  /// Used only when [asset] has no Figma frame. A framed asset fills its own
  /// frame with [BoxFit.cover] and the token's alignment.
  final BoxFit fit;

  /// Used only when [asset] has no Figma frame.
  final AlignmentGeometry alignment;

  /// True when [asset] carries a Figma frame. Parents let this widget set the
  /// height instead of forcing their own.
  bool get sizesToFrame => asset?.hasFrame ?? false;

  /// Height of one row when the content width is split into [columnCount] equal
  /// columns (e.g. Figma 1×4 strip: [columnCount] = 4).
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
    final bool usingFallback = asset == null;
    final bool framed = sizesToFrame;
    final String assetPath =
        asset?.resolveFor(context) ?? SDeckIcon.checkeredBackground;

    final Widget image = Container(
      width: framed ? null : (width ?? double.infinity),
      height: framed ? null : (height ?? double.infinity),
      decoration: BoxDecoration(
        borderRadius:
            borderRadius ?? BorderRadius.circular(SDeckRadius.borderRadius16),
        color: context.semantic.surfaceVariant,
        image: DecorationImage(
          image: AssetImage(assetPath),
          fit: framed ? BoxFit.cover : fit,
          alignment: framed ? asset!.alignment : alignment,
          // Themed art stays a single image. The checker is a seamless tile,
          // so other frame ratios (2:1, 3:1, 1:1) fill instead of letterboxing.
          repeat: usingFallback ? ImageRepeat.repeat : ImageRepeat.noRepeat,
        ),
      ),
    );

    if (!framed) return image;
    return AspectRatio(aspectRatio: asset!.aspectRatio, child: image);
  }
}
