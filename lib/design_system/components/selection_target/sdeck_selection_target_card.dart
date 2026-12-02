/*-------------------- sdeck_selection_target_card.dart --------------------*/
// Selection target card component for the SocialDeck design system.
// A horizontally-laid framed card used to present a primary call-to-action
// (e.g. "Create Party", "Join a Party") on top of a Rive/image background.
// Stateless and tappable — the parent supplies the title, description,
// optional background, and the onTap callback.
//
// Usage:
//   SDeckSelectionTargetCard(
//     title: 'Create Party',
//     description: 'Start a new game',
//     onTap: () => context.push('/parties/new'),
//   )
/*--------------------------------------------------------------------------*/

//-------------------------------- Imports -----------------------------------//
import 'package:flutter/material.dart';
import '../../themes/text_theme.dart';
import '../../tokens/index.dart';
import '../placeholders/sdeck_visual_placeholder.dart';

//============================ SDeckSelectionTargetCard ======================//
/// A framed horizontal card with a title, description and optional background
/// widget (Rive animation, image, video, etc.). Used for primary action tiles
/// such as "Create Party" / "Join a Party" on the home screen.
class SDeckSelectionTargetCard extends StatelessWidget {
  //------------------------------- Properties -----------------------------//
  /// Title shown at the top of the words column. Rendered with the H6 style.
  final String title;

  /// Supporting description shown beneath the title with the Caption style.
  final String description;

  /// Optional background widget (image, Rive animation, video, etc.) painted
  /// behind the content. Clipped to the card's rounded inner frame.
  final Widget? background;

  /// Convenience: image asset path used when [background] is null. Painted
  /// with `BoxFit.cover`.
  final String? backgroundAssetPath;

  /// Called when the card is tapped. When null the card is non-interactive.
  final VoidCallback? onTap;

  /// Optional fixed height. When null the card hugs its content.
  final double? height;

  /// Maximum card width (defaults to 482pt so right-aligned wide backgrounds
  /// never vertically crop on iPad/tablet screens). Pass null to uncap.
  final double? maxWidth;

  /// Optional drop shadow (e.g. Figma Home tutorial imageTarget 230:3681).
  final List<BoxShadow>? boxShadow;

  //------------------------------- Constructor ----------------------------//
  const SDeckSelectionTargetCard({
    super.key,
    required this.title,
    required this.description,
    this.background,
    this.backgroundAssetPath,
    this.onTap,
    this.height,
    this.maxWidth = 482.0,
    this.boxShadow,
  });

  //*************************** Build Method *******************************//
  @override
  Widget build(BuildContext context) {
    final BorderRadius outerRadius = BorderRadius.circular(
      SDeckRadius.borderRadius16,
    );
    final TextTheme textTheme = Theme.of(context).textTheme;

    final Widget card = Material(
      type: MaterialType.transparency,
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: outerRadius,
        splashFactory: NoSplash.splashFactory,
        overlayColor: const WidgetStatePropertyAll<Color?>(Colors.transparent),
        child: Container(
          width: double.infinity,
          height: height,
          decoration: BoxDecoration(
            color: context.semantic.surface,
            borderRadius: outerRadius,
            boxShadow: boxShadow,
          ),
          foregroundDecoration: BoxDecoration(
            borderRadius: outerRadius,
            border: Border.all(
              color: context.component.selectionTargetBorder,
              width: SDeckSize.size4,
              strokeAlign: BorderSide.strokeAlignInside,
            ),
          ),
          child: ClipRRect(
            borderRadius: outerRadius,
            child: _buildStack(context, textTheme),
          ),
        ),
      ),
    );

    if (maxWidth == null) return card;

    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        if (constraints.maxWidth <= maxWidth!) return card;
        return Align(
          alignment: Alignment.center,
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: maxWidth!,
              minHeight: constraints.minHeight,
              maxHeight: constraints.maxHeight,
            ),
            child: card,
          ),
        );
      },
    );
  }

  //*************************** Helper Methods *****************************//

  //----------------------------- Background ------------------------------//
  /// Paints the card background. Prefers an explicit [background] widget;
  /// falls back to [backgroundAssetPath]; otherwise renders nothing so the
  /// card surface shows through.
  /// A framed placeholder sets the card height. The border is painted on top
  /// of that frame, so it does not shrink the picture.
  Widget _buildStack(BuildContext context, TextTheme textTheme) {
    final Widget backgroundChild = _backgroundChild();
    final bool frameSizesCard =
        backgroundChild is SDeckVisualPlaceholder &&
        backgroundChild.sizesToFrame;
    final Widget content = _buildContent(context, textTheme);
    return Stack(
      fit: StackFit.passthrough,
      children: <Widget>[
        if (frameSizesCard)
          IgnorePointer(child: backgroundChild)
        else
          Positioned.fill(child: IgnorePointer(child: backgroundChild)),
        if (frameSizesCard) Positioned.fill(child: content) else content,
      ],
    );
  }

  Widget _backgroundChild() {
    if (background != null) return background!;
    if (backgroundAssetPath != null) {
      return Image.asset(
        backgroundAssetPath!,
        fit: BoxFit.cover,
        width: double.infinity,
        height: double.infinity,
      );
    }
    return const SizedBox.expand();
  }

  //----------------------------- Content ---------------------------------//
  /// Title + description column, centered vertically inside 16px padding.
  Widget _buildContent(BuildContext context, TextTheme textTheme) {
    return Padding(
      padding: const EdgeInsets.all(SDeckSpace.padding16),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: <Widget>[
          Expanded(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  title,
                  style: textTheme.h6.copyWith(
                    color: context.component.selectionTargetTitleText,
                  ),
                ),
                const SizedBox(height: SDeckSpace.gap4),
                Text(
                  description,
                  style: textTheme.caption.copyWith(
                    color: context.component.selectionTargetDescriptionText,
                  ),
                ),
              ],
            ),
            ),
          ),
        ],
      ),
    );
  }
}
