/*-------------------------- sdeck_disband_pose.dart -------------------------*/
// playerCard, variant "playerCardDisband" (Figma node 8072:8808).
// The card tilts slightly with its left fist on its hip while its right arm
// points off to the side, as the host disbanding the party.
//
// limbs.svg is the Figma export of the whole component with the card taken
// out, so both arms keep their exact rotation and position. The card is drawn
// on top in Flutter, the same paint order as Figma, so the face can take a
// different image per player.
//
// Size: the Figma frame is 119.2 x 72, but the tilted card overhangs it by
// 1 at the top. This widget uses the painted bounds (122 x 74) so nothing is
// clipped; the frame's top edge sits at y = 1.
//
// Usage:
//   const SDeckDisbandPose()
//   SDeckDisbandPose(image: Image.network(url, fit: BoxFit.cover))
/*--------------------------------------------------------------------------*/

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import 'sdeck_character_card.dart';

//------------------------------- SDeckDisbandPose -------------------------//
class SDeckDisbandPose extends StatelessWidget {
  // Painted size of the component (limbs.svg root size).
  static const double width = 122;
  static const double height = 74;

  static const String _limbsAsset =
      'assets/characters/disband_pose/limbs.svg';

  // Card centre in painted coordinates and its Figma rotation (-2.2deg).
  static const double _cardCenterX = 54.77;
  static const double _cardCenterY = 37.0;
  static const double _cardAngle = -2.2 * math.pi / 180;

  // Face of the card. Null uses the warm off-white empty face.
  final Widget? image;

  const SDeckDisbandPose({super.key, this.image});

  //*************************** Build Method ******************************//
  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: width,
      height: height,
      child: Stack(
        children: [
          SvgPicture.asset(_limbsAsset, width: width, height: height),
          Positioned(
            left: _cardCenterX - SDeckCharacterCard.width / 2,
            top: _cardCenterY - SDeckCharacterCard.height / 2,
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
