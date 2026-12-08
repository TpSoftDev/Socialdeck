/*------------------------ sdeck_carousel_card.dart ------------------------*/
// Carousel card component for the SocialDeck design system.
// A framed card that displays paged content (image, Rive animation, video,
// etc.) with a title, description, pagination indicator, and prev/next arrow
// controls. Stateless: the parent owns the current page and supplies the
// content to render and navigation callbacks.
//
// Usage:
//   SDeckCarouselCard(
//     title: "What's New?",
//     description: "Here's an update on what's going on...",
//     totalSegments: 3,
//     currentIndex: 0,
//     background: Image.asset('assets/...'),
//     onPrevious: () { ... },
//     onNext: () { ... },
//   )
//
/*--------------------------------------------------------------------------*/

//-------------------------------- Imports -----------------------------------//
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import '../../themes/text_theme.dart';
import '../../tokens/colors/index.dart';
import '../../tokens/icons/index.dart';
import '../../tokens/spacing/index.dart';
import '../pagination/sdeck_pagination_indicator.dart';
import '../placeholders/sdeck_visual_placeholder.dart';

//============================ SDeckCarouselCard =============================//
/// A framed carousel card displaying a single page of paged content with a
/// title, description, pagination indicator, and previous/next chevron
/// controls.
class SDeckCarouselCard extends StatelessWidget {
  //------------------------------- Properties -----------------------------//
  /// Title shown over the bottom-left of the card. Rendered with the H6 style.
  final String title;

  /// Supporting description shown beneath the title using the Caption style.
  final String description;

  /// Total number of carousel pages. Must be >= 1.
  final int totalSegments;

  /// Currently visible page, zero-indexed. Clamped to a valid range.
  final int currentIndex;

  /// Optional background widget (image, Rive animation, video, etc.) painted
  /// behind the content. The card clips it to its rounded inner frame.
  final Widget? background;

  /// Convenience: image asset path used when [background] is null. Painted
  /// with `BoxFit.cover`.
  final String? backgroundAssetPath;

  /// Optional fixed height. If null the card fills the parent's height.
  final double? height;

  /// Called when the user taps the left chevron.
  final VoidCallback? onPrevious;

  /// Called when the user taps the right chevron.
  final VoidCallback? onNext;

  /// Side chevrons. Off keeps the callbacks; the arrows are just not drawn.
  final bool showArrows;

  /// Page dots under the description. Off keeps [totalSegments].
  final bool showIndicator;

  /// Caption under the title. Off keeps [description] for a later carousel.
  final bool showDescription;

  //------------------------------- Constructor ----------------------------//
  const SDeckCarouselCard({
    super.key,
    required this.title,
    required this.description,
    required this.totalSegments,
    required this.currentIndex,
    this.background,
    this.backgroundAssetPath,
    this.height,
    this.onPrevious,
    this.onNext,
    this.showArrows = true,
    this.showIndicator = true,
    this.showDescription = true,
  }) : assert(totalSegments >= 1, 'totalSegments must be at least 1');

  //*************************** Build Method *******************************//
  @override
  Widget build(BuildContext context) {
    final double outerR = SDeckRadius.borderRadius16;
    final double stroke = SDeckSize.size4;
    final BorderRadius outerRadius = BorderRadius.circular(outerR);
    // [height] must be finite when this card sits in a scrollable column; null
    // or non-finite values would give the inner [Stack] unbounded height and
    // huge [RenderFlex] overflows.
    final Widget? carouselBackground = background;
    final bool frameSizesCard =
        carouselBackground is SDeckVisualPlaceholder &&
        carouselBackground.sizesToFrame;
    final double layoutHeight = switch (height) {
      null => 280.0,
      final double h when h.isFinite && h > 0 => h,
      _ => 280.0,
    };

    final Widget framed = Container(
      width: double.infinity,
      height: frameSizesCard ? null : layoutHeight,
      decoration: BoxDecoration(
        color: context.semantic.surface,
        borderRadius: outerRadius,
      ),
      foregroundDecoration: BoxDecoration(
        borderRadius: outerRadius,
        border: Border.all(
          color: context.component.carouselBorder,
          width: stroke,
          strokeAlign: BorderSide.strokeAlignInside,
        ),
      ),
      child: ClipRRect(
        borderRadius: outerRadius,
        child: Stack(
          fit: StackFit.passthrough,
          children: <Widget>[
            if (frameSizesCard)
              IgnorePointer(child: carouselBackground)
            else
              _buildBackground(context),
            _buildContent(context),
            if (showArrows) _buildArrows(context),
          ],
        ),
      ),
    );

    if (frameSizesCard) return framed;
    return SizedBox(width: double.infinity, height: layoutHeight, child: framed);
  }

  //*************************** Helper Methods *****************************//

  //----------------------------- Background ------------------------------//
  /// Paints the carousel background. Prefers an explicit [background] widget;
  /// falls back to [backgroundAssetPath]; otherwise paints a transparent
  /// placeholder so the surface color shows through.
  Widget _buildBackground(BuildContext context) {
    Widget child;
    if (background != null) {
      child = background!;
    } else if (backgroundAssetPath != null) {
      child = Image.asset(
        backgroundAssetPath!,
        fit: BoxFit.cover,
        width: double.infinity,
        height: double.infinity,
      );
    } else {
      child = const SizedBox.expand();
    }
    return Positioned.fill(child: IgnorePointer(child: child));
  }

  //----------------------------- Content ---------------------------------//
  /// Title, description, and pagination indicator pinned to the bottom of
  /// the card with 16px padding on all sides.
  ///
  /// Uses [Positioned] + [mainAxisSize: min] so the overlay column never
  /// expands to unbounded [Stack] height (avoids massive vertical overflow
  /// when this card appears inside a [SingleChildScrollView]).
  Widget _buildContent(BuildContext context) {
    final TextTheme textTheme = Theme.of(context).textTheme;

    return Positioned(
      left: 0,
      right: 0,
      bottom: 0,
      child: Padding(
        padding: const EdgeInsets.all(SDeckSpace.padding16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.end,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: <Widget>[
            Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                SizedBox(
                  width: double.infinity,
                  child: Text(
                    title,
                    style: textTheme.h6.copyWith(
                      color: context.component.carouselTitleText,
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                if (showDescription) ...<Widget>[
                  const SizedBox(height: SDeckSpace.gap4),
                  SizedBox(
                    width: double.infinity,
                    child: Text(
                      description,
                      style: textTheme.caption.copyWith(
                        color: context.component.carouselDescriptionText,
                      ),
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ],
            ),
            if (showIndicator) ...<Widget>[
              const SizedBox(height: SDeckSpace.gap8), // Figma: Space/Gap/gap8
              SDeckPaginationIndicator(
                totalSegments: totalSegments,
                currentIndex: currentIndex,
              ),
            ],
          ],
        ),
      ),
    );
  }

  //----------------------------- Arrows ----------------------------------//
  /// Left + right chevron arrows pinned to the vertical center of the card,
  /// aligned to the left/right edges. Each chevron has a 20×48 visual frame
  /// inside a 48×48 tap target.
  Widget _buildArrows(BuildContext context) {
    return Positioned.fill(
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: <Widget>[
          _CarouselChevron(
            iconAsset: SDeckIcon.leftChevron,
            color: context.component.carouselIconArrow,
            onTap: onPrevious,
            semanticsLabel: 'Previous slide',
            isLeading: true,
          ),
          _CarouselChevron(
            iconAsset: SDeckIcon.rightChevron,
            color: context.component.carouselIconArrow,
            onTap: onNext,
            semanticsLabel: 'Next slide',
            isLeading: false,
          ),
        ],
      ),
    );
  }
}

//============================ _CarouselChevron ==============================//
/// Figma carousel chevron: **20×48** artwork inside a **48×48** min tap target
/// (node 314:2816). Uses [carouselIconArrow] for a light stroke, not a full
/// 48px icon tile.
class _CarouselChevron extends StatelessWidget {
  final String iconAsset;
  final Color color;
  final VoidCallback? onTap;
  final String semanticsLabel;
  final bool isLeading;

  const _CarouselChevron({
    required this.iconAsset,
    required this.color,
    required this.semanticsLabel,
    required this.isLeading,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    const double chevronFrameWidth = 20.0;
    const double tapSize = SDeckSize.size48;
    final double overshoot = (tapSize - chevronFrameWidth) / 2;

    return SizedBox(
      width: chevronFrameWidth,
      height: tapSize,
      child: Stack(
        clipBehavior: Clip.none,
        alignment: Alignment.center,
        children: <Widget>[
          Positioned(
            left: isLeading ? -overshoot : null,
            right: isLeading ? null : -overshoot,
            child: Semantics(
              button: true,
              label: semanticsLabel,
              child: Material(
                type: MaterialType.transparency,
                color: Colors.transparent,
                child: InkWell(
                  onTap: onTap,
                  splashFactory: NoSplash.splashFactory,
                  overlayColor:
                      const WidgetStatePropertyAll<Color?>(Colors.transparent),
                  borderRadius:
                      BorderRadius.circular(SDeckRadius.borderRadius8),
                  child: SizedBox(
                    width: tapSize,
                    height: tapSize,
                    child: Align(
                      alignment: isLeading
                          ? Alignment.centerLeft
                          : Alignment.centerRight,
                      child: Padding(
                        padding: EdgeInsets.only(
                          left: isLeading ? overshoot : 0,
                          right: isLeading ? 0 : overshoot,
                        ),
                        child: SvgPicture.asset(
                          iconAsset,
                          width: chevronFrameWidth,
                          height: tapSize,
                          fit: BoxFit.contain,
                          alignment: isLeading
                              ? Alignment.centerLeft
                              : Alignment.centerRight,
                          colorFilter: ColorFilter.mode(color, BlendMode.srcIn),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
