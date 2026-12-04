/*----------------------- sdeck_speech_bubble.dart -------------------------*/
// Figma Speech Bubble. A full-width rounded container with centered text.
//   medium — H6, 24px / 30px line height
//   large  — H5, 28px / 36px line height
//
// Surface is white in both modes. Text is brand cool gray darkest
// (#1F1F1F in light, #404040 in dark). The 4px border is scrim,
// #1F1F1F at 25% in both modes.
//
// Usage:
//   SDeckSpeechBubble(text: 'Bubble Text')
//   SDeckSpeechBubble(text: 'Bubble Text', size: SDeckSpeechBubbleSize.large)
/*--------------------------------------------------------------------------*/

import 'package:flutter/material.dart';

import '../../tokens/index.dart';

//======================== SDeckSpeechBubbleSize =============================//
enum SDeckSpeechBubbleSize { medium, large }

//======================== SDeckSpeechBubble ================================//
class SDeckSpeechBubble extends StatelessWidget {
  final String text;
  final SDeckSpeechBubbleSize size;

  /// Reduces padding and dynamically sizes the prompt text.
  /// Defaults to false to preserve existing speech bubble layouts.
  final bool compact;

  static const double _minimumFontSize = 16.0;
  static const int _preferredLineCount = 3;

  const SDeckSpeechBubble({
    super.key,
    required this.text,
    this.size = SDeckSpeechBubbleSize.medium,
    this.compact = false,
  });

  @override
  Widget build(BuildContext context) {
    final TextStyle baseStyle = _textStyle(context);

    return Container(
      width: double.infinity,
      padding:
          compact
              ? const EdgeInsets.symmetric(horizontal: 16, vertical: 12)
              : const EdgeInsets.all(SDeckSpace.padding24),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: SDeckBaseColors.white,
        borderRadius: BorderRadius.circular(SDeckRadius.borderRadius32),
        border: Border.all(
          color: context.semantic.scrim,
          width: SDeckSize.size4,
        ),
      ),
      child:
          compact
              ? LayoutBuilder(
                builder: (context, constraints) {
                  final TextStyle fittedStyle = _fitTextStyle(
                    context,
                    baseStyle,
                    constraints.maxWidth,
                  );

                  return Text(
                    text,
                    textAlign: TextAlign.center,
                    softWrap: true,
                    style: fittedStyle,
                  );
                },
              )
              : Text(text, textAlign: TextAlign.center, style: baseStyle),
    );
  }

  /// Finds the largest font size that fits the preferred number of lines.
  /// Long prompts remain fully readable at the minimum font size.
  TextStyle _fitTextStyle(
    BuildContext context,
    TextStyle baseStyle,
    double availableWidth,
  ) {
    if (!availableWidth.isFinite || availableWidth <= 0) {
      return baseStyle;
    }

    double fontSize = baseStyle.fontSize ?? 24.0;

    final TextPainter painter = TextPainter(
      textDirection: Directionality.of(context),
      textAlign: TextAlign.center,
      textScaler: MediaQuery.textScalerOf(context),
      maxLines: _preferredLineCount,
      locale: Localizations.maybeLocaleOf(context),
    );

    try {
      while (fontSize > _minimumFontSize) {
        final TextStyle candidate = baseStyle.copyWith(fontSize: fontSize);

        painter.text = TextSpan(text: text, style: candidate);

        painter.layout(maxWidth: availableWidth);

        if (!painter.didExceedMaxLines) {
          return candidate;
        }

        fontSize -= 1.0;
      }

      // Allow additional lines if the full prompt cannot fit
      // into three lines at the minimum font size.
      return baseStyle.copyWith(fontSize: _minimumFontSize);
    } finally {
      painter.dispose();
    }
  }

  TextStyle _textStyle(BuildContext context) {
    final bool large = size == SDeckSpeechBubbleSize.large;

    final double fontSize = large ? SDeckFontSizes.h5 : SDeckFontSizes.h6;

    final double lineHeight = large ? SDeckLineHeights.h5 : SDeckLineHeights.h6;

    final TextStyle base =
        Theme.of(context).textTheme.titleLarge ?? const TextStyle();

    return base.copyWith(
      fontSize: fontSize,
      fontWeight: SDeckFontWeights.semiBold,
      height: lineHeight / fontSize,
      color: SDeckBrandColors.coolGrayDarkest(Theme.of(context).brightness),
    );
  }
}
