import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import 'sdeck_character_card.dart';

/// Figma playerCardIdle pose, with a customizable card face.
class SDeckIdlePose extends StatelessWidget {
  static const double size = 128;

  static const String _limbsAsset =
      'assets/characters/idle_pose/limbs.svg';

  static const double _cardLeft = 37.44290;
  static const double _cardTop = 22.64370;
  static const double _cardAngle = -0.00558950;

  final Widget? image;

  const SDeckIdlePose({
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