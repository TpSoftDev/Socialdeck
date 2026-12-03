import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import 'sdeck_character_card.dart';

/// Figma playerCardBang pose, with a customizable card face.
class SDeckBangPose extends StatelessWidget {
  static const double size = 128;

  static const String _limbsAsset =
      'assets/characters/bang_pose/limbs.svg';

  static const double _cardLeft = 38.53010;
  static const double _cardTop = 22.80890;
  static const double _cardAngle = 0.16409196;

  final Widget? image;

  const SDeckBangPose({
    super.key,
    this.image,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox.square(
      dimension: size,
      child: Stack(
        clipBehavior: Clip.hardEdge,
        children: [
          SvgPicture.asset(
            _limbsAsset,
            width: size,
            height: size,
          ),
          Positioned(
            left: _cardLeft,
            top: _cardTop,
            width: SDeckCharacterCard.width,
            height: SDeckCharacterCard.height,
            child: Transform.rotate(
              angle: _cardAngle,
              child: SDeckCharacterCard(
                image: image,
              ),
            ),
          ),
        ],
      ),
    );
  }
}