/*------------------------ sdeck_this_guy_pose.dart ------------------------*/
// playerCard, variant "playerCardThisGuy" (Figma node 8055:2727).
// A 128 x 128 frame: both fists are raised, with a straight leg and a
// side-foot leg below.
//
// limbs.svg is the Figma export of the whole frame with the card taken out,
// so every limb keeps its exact rotation and position. The card is drawn on
// top in Flutter, the same paint order as Figma, so the face can take a
// different image per player.
//
// Usage:
//   const SDeckThisGuyPose()
//   SDeckThisGuyPose(image: Image.asset(path, fit: BoxFit.cover))
/*--------------------------------------------------------------------------*/

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import 'sdeck_character_card.dart';

//------------------------------- SDeckThisGuyPose -------------------------//
class SDeckThisGuyPose extends StatelessWidget {
  // Figma frame size. The component clips to this box.
  static const double size = 128;

  static const String _limbsAsset = 'assets/characters/this_guy_pose/limbs.svg';

  // Card center inside the frame, from the exported card path. The card is
  // rotated 0.28 degrees around that center.
  static const double _cardLeft = 38.67685;
  static const double _cardTop = 21.92785;
  static const double _cardAngle = 0.284 * math.pi / 180;

  // Face of the card. Null uses the warm off-white empty face.
  final Widget? image;

  const SDeckThisGuyPose({super.key, this.image});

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
