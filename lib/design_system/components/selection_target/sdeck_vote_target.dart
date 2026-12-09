/*-------------------------- sdeck_vote_target.dart ---------------------------*/
// Vote target for a tournament matchup band.
// One full-width row: a playing card in one column and a rank in the other.
// Light and dark colors come from the theme.
//
// Usage:
//   SDeckVoteTarget(
//     label: '#1',
//     color: SDeckVoteTargetColor.tangerine,
//     cardPosition: SDeckVoteTargetCardPosition.left,
//   )
/*--------------------------------------------------------------------------*/

import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../themes/text_theme.dart';
import '../../tokens/index.dart';
import '../avatar/profile_card_enums.dart';
import '../avatar/sdeck_profile_card_placeholder.dart';
import '../cards/playing_card_enums.dart';
import '../cards/sdeck_playing_card.dart';
import 'vote_target_enums.dart';

//------------------------------- SDeckVoteTarget ----------------------------//
class SDeckVoteTarget extends StatelessWidget {
  static const double _cardTiltDegrees = -1.25;

  static const double _voterSize = 64;
  static const double _voterClusterWidth = 180;

  static const double _captionPhotoSize = 96;

  /// Rank or player name shown in the open column.
  /// Hidden when [voters] is not empty and [caption] is null.
  final String label;

  final SDeckVoteTargetColor color;
  final SDeckVoteTargetCardPosition cardPosition;

  final bool selected;
  final bool showInfo;

  /// Line under the rank, such as Selected or You.
  final String? caption;

  final List<SDeckVoteTargetVoter> voters;

  /// Painted instead of [voters] when a screen already has each voter's photo.
  final List<Widget> voterAvatars;

  final String? imagePath;
  final double scale;
  final double panX;
  final double panY;

  /// A pair uses 308. A throuple uses 205.33.
  final double? height;

  const SDeckVoteTarget({
    super.key,
    required this.label,
    this.color = SDeckVoteTargetColor.tangerine,
    this.cardPosition = SDeckVoteTargetCardPosition.left,
    this.selected = false,
    this.showInfo = true,
    this.caption,
    this.voters = const [],
    this.voterAvatars = const [],
    this.imagePath,
    this.scale = 1.0,
    this.panX = 0.0,
    this.panY = 0.0,
    this.height,
  });

  bool get _hasFaces => voters.isNotEmpty || voterAvatars.isNotEmpty;

  List<Widget> get _faces =>
      voterAvatars.isNotEmpty
          ? voterAvatars
          : [for (final voter in voters) _photo(voter)];

  @override
  Widget build(BuildContext context) {
    final Color surface = switch ((color, selected)) {
      (SDeckVoteTargetColor.tangerine, false) =>
        context.component.voteTargetSurfaceTangerine,
      (SDeckVoteTargetColor.tangerine, true) =>
        context.component.voteTargetSurfaceTangerineSelected,
      (SDeckVoteTargetColor.mintGreen, false) =>
        context.component.voteTargetSurfaceMintGreen,
      (SDeckVoteTargetColor.mintGreen, true) =>
        context.component.voteTargetSurfaceMintGreenSelected,
    };

    final Color titleColor = switch ((color, selected)) {
      (SDeckVoteTargetColor.tangerine, false) =>
        context.component.voteTargetTitleTangerine,
      (SDeckVoteTargetColor.tangerine, true) =>
        context.component.voteTargetTitleTangerineSelected,
      (SDeckVoteTargetColor.mintGreen, false) =>
        context.component.voteTargetTitleMintGreen,
      (SDeckVoteTargetColor.mintGreen, true) =>
        context.component.voteTargetTitleMintGreenSelected,
    };

    final Color descriptionColor = switch (color) {
      SDeckVoteTargetColor.tangerine =>
        context.component.voteTargetDescriptionTangerine,
      SDeckVoteTargetColor.mintGreen =>
        context.component.voteTargetDescriptionMintGreen,
    };

    final Color band = surface;

    final Widget card = Transform.rotate(
      angle: _cardTiltDegrees * math.pi / 180,
      child: SDeckPlayingCard(
        size: SDeckPlayingCardSize.medium,
        shadow: SDeckPlayingCardShadow.medium,
        imagePath: imagePath,
        scale: scale,
        panX: panX,
        panY: panY,
      ),
    );

    // Keep player names and ranks on a single line.
    // Flutter adds an ellipsis when the available width is exceeded.
    final Widget rank = SizedBox(
      width: double.infinity,
      child: Text(
        label,
        textAlign: TextAlign.center,
        maxLines: 1,
        softWrap: false,
        overflow: TextOverflow.ellipsis,
        style: Theme.of(context).textTheme.h1.copyWith(color: titleColor),
      ),
    );

    final Widget info = AnimatedSwitcher(
      duration: const Duration(milliseconds: 400),
      child:
          showInfo
              ? KeyedSubtree(
                key: ValueKey(caption ?? (_hasFaces ? 'votes' : 'rank')),
                child: _info(context, rank, descriptionColor),
              )
              : const SizedBox.shrink(),
    );

    final bool cardOnLeft = cardPosition == SDeckVoteTargetCardPosition.left;

    final row = ColoredBox(
      color: band,
      child: Padding(
        padding: const EdgeInsets.all(SDeckSpace.padding16),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Expanded(child: Center(child: cardOnLeft ? card : info)),
            const SizedBox(width: SDeckSpace.gap12),
            Expanded(child: Center(child: cardOnLeft ? info : card)),
          ],
        ),
      ),
    );

    if (height == null) return row;

    return SizedBox(
      height: height,
      width: double.infinity,
      child: ColoredBox(color: band, child: Center(child: row.child)),
    );
  }

  Widget _info(BuildContext context, Widget rank, Color descriptionColor) {
    if (caption == null) {
      return _hasFaces ? _voterCluster() : rank;
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        rank,
        Text(
          caption!,
          textAlign: TextAlign.center,
          maxLines: 1,
          softWrap: false,
          overflow: TextOverflow.ellipsis,
          style: Theme.of(
            context,
          ).textTheme.bodyLarge?.copyWith(color: descriptionColor),
        ),
        if (_hasFaces) ...[
          const SizedBox(height: SDeckSpace.gap16),
          SizedBox(
            width: _captionPhotoSize,
            height: _captionPhotoSize,
            child: _faces.first,
          ),
        ],
      ],
    );
  }

  Widget _voterCluster() {
    return SizedBox(
      width: _voterClusterWidth,
      child: Wrap(
        spacing: SDeckSpace.gap8,
        runSpacing: SDeckSpace.gap8,
        alignment: WrapAlignment.center,
        children: [
          for (var i = 0; i < _faces.length; i++)
            TweenAnimationBuilder<double>(
              key: ValueKey(i),
              tween: Tween(begin: 0, end: 1),
              duration: const Duration(milliseconds: 300),
              builder:
                  (context, value, child) =>
                      Opacity(opacity: value, child: child),
              child: SizedBox(
                width: _voterSize,
                height: _voterSize,
                child: _faces[i],
              ),
            ),
        ],
      ),
    );
  }

  Widget _photo(SDeckVoteTargetVoter voter) {
    return SDeckProfileCardPlaceholder(
      variant: SDeckProfileCardVariant.responsive,
      photoUrl: voter.photoUrl,
      scale: voter.scale,
      panX: voter.panX,
      panY: voter.panY,
      rotation: voter.rotation,
    );
  }
}
