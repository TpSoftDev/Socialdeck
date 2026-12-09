/*----------------------- sdeck_friend_block_target.dart ---------------------*/
// A compact friend card used in 3-column grids across the social screens.
// Shows a circular avatar, username, and one of two optional indicator rows.
//
// Use indicatorText for the activity status on the social page.
// Use mutualFriendText for the mutual friend count on the find friends page.
// Only one indicator should be set at a time. Both null hides the indicator row.
//
// Usage:
//   SDeckFriendBlockTarget(username: 'tpsoftdev')
//   SDeckFriendBlockTarget(username: 'tpsoftdev', indicatorText: 'In Party')
//   SDeckFriendBlockTarget(
//     username: 'tpsoftdev',
//     profile: SDeckProfileCardPlaceholder(
//       photoUrl: user.photoUrl,
//       scale: user.scale,
//       panX: user.panX,
//       panY: user.panY,
//       rotation: user.rotation,
//       variant: SDeckProfileCardVariant.responsive,
//     ),
//     indicatorText: 'In Party',
//   )
/*--------------------------------------------------------------------------*/

import 'package:flutter/material.dart';
import '../../tokens/index.dart';
import '../../helpers/index.dart';
import '../../themes/text_theme.dart';
import '../avatar/profile_card_enums.dart';
import '../avatar/sdeck_profile_card_placeholder.dart';
import '../placeholders/sdeck_visual_placeholder.dart';
import '../status/sdeck_dot_indicator.dart';
import 'friend_block_target_enums.dart';


class SDeckFriendBlockTarget extends StatelessWidget {
  //------------------------------- Properties ---------------------------------//

  final String username;

  // Figma profileCard for the grid avatar. Defaults to responsive placeholder.
  // Ignored when [userId] is set; that id is read through the profile provider.
  final Widget profile;

  /// Saved profile for this friend. Null keeps [profile].
  final String? userId;

  // Activity status indicator shown as a green dot with text. Used on the social page.
  // Mutually exclusive with mutualFriendText.
  final String? indicatorText;

  // Mutual friend indicator: text + 16px avatar thumbnail. Used on the
  // find friends page. Mutually exclusive with indicatorText.
  final String? mutualFriendText;

  // The mutual friend's profile avatar shown in the indicator row.
  // Falls back to a visual placeholder when null.
  final Widget? mutualFriendAvatar;

  final SDeckFriendBlockTargetState state;

  final VoidCallback? onTap;

  //*************************** Constructor **********************************//
  const SDeckFriendBlockTarget({
    super.key,
    required this.username,
    this.profile = const SDeckProfileCardPlaceholder(
      variant: SDeckProfileCardVariant.responsive,
    ),
    this.userId,
    this.indicatorText,
    this.mutualFriendText,
    this.mutualFriendAvatar,
    this.state = SDeckFriendBlockTargetState.enabled,
    this.onTap,
  });

  Widget get _avatar =>
      userId == null
          ? profile
          : SDeckProfileCardPlaceholder(
              userId: userId,
              variant: SDeckProfileCardVariant.responsive,
            );

  //*************************** Build ****************************************//
  @override
  Widget build(BuildContext context) {
    final bool isSelected = state == SDeckFriendBlockTargetState.selected;
    final BorderRadius selectedRadius = BorderRadius.circular(
      SDeckRadius.borderRadius16,
    );

    Widget card = Column(
          mainAxisSize: MainAxisSize.max,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            //------------------- Avatar -------------------//
            // Expanded fills the remaining cell height after the text block.
            // Center + AspectRatio(1) ensures the avatar is always a perfect square
            // regardless of how much vertical space Expanded provides.
            Expanded(
              child: Center(child: _avatar),
            ),

            const SizedBox(height: SDeckSpace.gap4),

            //------------------- Text block ---------------//
            Padding(
              padding: const EdgeInsets.only(bottom: SDeckSpace.padding4),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Text(
                    username,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.caption.copyWith(
                          color: context.component.selectionTargetTitleText,
                        ),
                  ),
                  //--- activity indicator: green dot + text ---//
                  if (indicatorText != null)
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const SDeckDotIndicator(
                          color: SDeckDotIndicatorColor.green,
                        ),
                        const SizedBox(width: SDeckSpace.gap4),
                        Text(
                          indicatorText!,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.footer.copyWith(
                                color: context.semantic.secondary,
                              ),
                        ),
                      ],
                    ),

                  //--- mutual friend indicator: text + 16px avatar ---//
                  if (mutualFriendText != null)
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          mutualFriendText!,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.footer.copyWith(
                                color: context.semantic.secondary,
                              ),
                        ),
                        const SizedBox(width: SDeckSpace.gap4),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(
                            SDeckRadius.borderRadius4,
                          ),
                          child: SizedBox(
                            width: SDeckSize.size16,
                            height: SDeckSize.size16,
                            child: mutualFriendAvatar ??
                                SDeckVisualPlaceholder(
                                  borderRadius: BorderRadius.circular(
                                    SDeckRadius.borderRadius4,
                                  ),
                                ),
                          ),
                        ),
                      ],
                    ),
                ],
              ),
            ),
          ],
        );

    if (isSelected) {
      // A 4px outside stroke, concentric with the darker border. BoxShadow
      // spread inflates the corner radius, so the faint ring is painted as a
      // real border on a rect 4px larger (radius 16 + 4) instead of a glow.
      const double ring = SDeckSize.size4;
      card = Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned(
            left: -ring,
            top: -ring,
            right: -ring,
            bottom: -ring,
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(
                    SDeckRadius.borderRadius16 + ring,
                  ),
                  border: Border.all(
                    color: context.semantic.info.withValues(alpha: 0.25),
                    width: ring,
                  ),
                ),
              ),
            ),
          ),
          DecoratedBox(
            decoration: BoxDecoration(
              color: context.semantic.surfaceInfo,
              borderRadius: selectedRadius,
            ),
            child: DecoratedBox(
              decoration: BoxDecoration(
                border: Border.all(
                  color: context.semantic.info,
                  width: ring,
                ),
                borderRadius: selectedRadius,
              ),
              child: Padding(
                padding: const EdgeInsets.all(ring),
                child: card,
              ),
            ),
          ),
        ],
      );
    }

    return GestureDetector(
      onTap: onTap,
      child: card,
    );
  }
}
