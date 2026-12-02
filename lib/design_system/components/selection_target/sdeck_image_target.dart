/*------------------------ sdeck_image_target.dart --------------------------*/
// imageTarget (Rive) component — matches Figma imageTarget (Rive).
// Supports two types:
//   default_ — title + description, used as a full-width entry card.
//   profile  — title + AvatarIndicator + optional InlineNavLink, used inside
//              the profileBottomSheet.
//
// Usage:
//   SDeckImageTarget(
//     title: 'Find Friends',
//     description: 'Search and request to be friends',
//     onTap: () => context.go('/find-friends'),
//   )
//
//   SDeckImageTarget(
//     type: SDeckImageTargetType.profile,
//     title: 'Username',
//     avatarIndicatorText: 'In Party',
//     navLink: true,
//     navLinkTitle: 'View Profile',
//     onNavLinkTap: () {},
//   )
/*--------------------------------------------------------------------------*/

import 'package:flutter/material.dart';
import '../../themes/text_theme.dart';
import '../../tokens/index.dart';
import '../placeholders/sdeck_visual_placeholder.dart';
import '../navigation/sdeck_inline_nav_link.dart';
import '../status/sdeck_avatar_indicator.dart';

//========================= SDeckImageTargetType ==============================//
// Matches Figma imageTarget (Rive) > Type dropdown.
enum SDeckImageTargetType { default_, profile }

//============================= SDeckImageTarget ==============================//
class SDeckImageTarget extends StatelessWidget {
  //------------------------------- Properties --------------------------------//

  /// Matches Figma imageTarget (Rive) > Type.
  final SDeckImageTargetType type;

  /// Title shown in the words column. Rendered with H6 style.
  final String title;

  /// Description shown beneath the title. Only rendered for the default type.
  final String description;

  /// Optional background widget (Rive, image, etc.) painted behind the card.
  final Widget? background;

  /// Shorthand for a plain image background. Ignored when background is set.
  final String? backgroundAssetPath;

  /// Matches Figma imageTarget (Rive) > Nav Link? — shows the InlineNavLink
  /// on the right side. Only applies to the profile type.
  final bool navLink;

  /// Title passed to the InlineNavLink. Only used when navLink is true.
  final String navLinkTitle;

  /// Callback for the InlineNavLink tap.
  final VoidCallback? onNavLinkTap;

  /// Matches Figma Avatar Indicator > Type. Only used for the profile type.
  final SDeckAvatarIndicatorType avatarIndicatorType;

  /// Matches Figma Avatar Indicator > Text. Only used for the profile type.
  final String avatarIndicatorText;

  /// Optional 16×16 trailing thumbnail on the Avatar Indicator.
  final Widget? avatarIndicatorAvatar;

  /// Called when the card is tapped. When null the card is non-interactive.
  final VoidCallback? onTap;

  /// Optional fixed height. When null the card hugs its content.
  final double? height;

  /// Maximum card width (defaults to 482pt so right-aligned wide backgrounds
  /// never vertically crop on iPad/tablet screens). Pass null to uncap.
  final double? maxWidth;

  /// Optional drop shadow.
  final List<BoxShadow>? boxShadow;

  /// Centers the words column horizontally instead of aligning it to the left.
  final bool centerContent;

  //------------------------------- Constructor -------------------------------//
  const SDeckImageTarget({
    super.key,
    this.type = SDeckImageTargetType.default_,
    required this.title,
    this.description = '',
    this.background,
    this.backgroundAssetPath,
    this.navLink = false,
    this.navLinkTitle = 'Title',
    this.onNavLinkTap,
    this.avatarIndicatorType = SDeckAvatarIndicatorType.inGame,
    this.avatarIndicatorText = 'Text',
    this.avatarIndicatorAvatar,
    this.onTap,
    this.height,
    this.maxWidth = 482.0,
    this.boxShadow,
    this.centerContent = false,
  });

  //*************************** Build Method **********************************//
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

  //*************************** Helper Methods ********************************//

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
    return const SDeckVisualPlaceholder(
      height: double.infinity,
      borderRadius: BorderRadius.zero,
    );
  }

  Widget _buildContent(BuildContext context, TextTheme textTheme) {
    return Padding(
      padding: const EdgeInsets.all(SDeckSpace.padding16),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: <Widget>[
          Expanded(child: _buildWords(context, textTheme)),
          if (type == SDeckImageTargetType.profile && navLink) ...[
            const SizedBox(width: SDeckSpace.gap4),
            SDeckInlineNavLink(title: navLinkTitle, onTap: onNavLinkTap),
          ],
        ],
      ),
    );
  }

  Widget _buildWords(BuildContext context, TextTheme textTheme) {
    final CrossAxisAlignment crossAxisAlignment =
        centerContent ? CrossAxisAlignment.center : CrossAxisAlignment.start;
    final TextAlign? textAlign = centerContent ? TextAlign.center : null;

    return FittedBox(
      fit: BoxFit.scaleDown,
      alignment: centerContent ? Alignment.center : Alignment.centerLeft,
      child: switch (type) {
      SDeckImageTargetType.default_ => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: crossAxisAlignment,
        children: <Widget>[
          Text(
            title,
            textAlign: textAlign,
            style: textTheme.h6.copyWith(
              color: context.component.selectionTargetTitleText,
            ),
          ),
          const SizedBox(height: SDeckSpace.gap4),
          Text(
            description,
            textAlign: textAlign,
            style: textTheme.caption.copyWith(
              color: context.component.selectionTargetDescriptionText,
            ),
          ),
        ],
      ),
      SDeckImageTargetType.profile => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: crossAxisAlignment,
        children: <Widget>[
          Text(
            title,
            textAlign: textAlign,
            style: textTheme.h6.copyWith(
              color: context.component.selectionTargetTitleText,
            ),
          ),
          const SizedBox(height: SDeckSpace.gap4),
          SDeckAvatarIndicator(
            type: avatarIndicatorType,
            text: avatarIndicatorText,
            avatar: avatarIndicatorAvatar,
          ),
        ],
      ),
    },
    );
  }
}
