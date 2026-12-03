/*------------------------ sdeck_thumb_up_pose.dart -----------------------*/
// playerCard, variant "playerCardThumbUp" (Figma node 8055:2737).
// A 128 x 128 frame: the left hand gives a thumbs up, the right arm hangs
// at the card's side, and the legs sit below.
//
// limbs.svg is the Figma export of the whole frame with the card taken out,
// so every limb keeps its exact rotation and position. The card is drawn on
// top in Flutter, the same paint order as Figma, so the face can take a
// different image per player.
//
// Usage:
//   const SDeckThumbUpPose()
//   SDeckThumbUpPose(image: Image.asset(path, fit: BoxFit.cover))
/*--------------------------------------------------------------------------*/

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import 'sdeck_character_card.dart';

//------------------------------- SDeckThumbUpPose -------------------------//
class SDeckThumbUpPose extends StatelessWidget {
  // Figma frame size. The component clips to this box.
  static const double size = 128;

  static const String _limbsAsset = 'assets/characters/thumb_up_pose/limbs.svg';

  // Card center inside the frame, from the exported card path. The card is
  // rotated 1.62 degrees clockwise around that center.
  static const double _cardLeft = 39.35545;
  static const double _cardTop = 21.2954;
  static const double _cardAngle = 1.62055 * math.pi / 180;

  // Face of the card. Null uses the warm off-white empty face.
  final Widget? image;

  const SDeckThumbUpPose({super.key, this.image});

  //*************************** Build Method ******************************//
  @override
  Widget build(BuildContext context) {
    return SizedBox.square(
      dimension: size,
      child: Stack(
        clipBehavior: Clip.hardEdge,
        children: [
          SvgPicture.asset(_limbsAsset, width: size, height: size),
          Positioned(
            left: _cardLeft,
            top: _cardTop,
            width: SDeckCharacterCard.width,
            height: SDeckCharacterCard.height,
            child: Transform.rotate(
              angle: _cardAngle,
              child: SDeckCharacterCard(image: image),
            ),
          ),
        ],
      ),
    );
  }
}
