/*--------------------------- sdeck_leave_pose.dart --------------------------*/
// playerCard, variant "playerCardLeave" (Figma node 8072:8567).
// The card tilts slightly while its left hand grips the edge and its right
// arm points off to the side, as a player leaving the party.
//
// limbs.svg is the Figma export of the whole component with the card taken
// out, so both arms keep their exact rotation and position. The card is drawn
// on top in Flutter, the same paint order as Figma, so the face can take a
// different image per player.
//
// Size: the Figma frame is 119.2 x 72, but the tilted card overhangs it by
// 2.19 at the top. This widget uses the painted bounds (122 x 77) so nothing
// is clipped; the frame's top edge sits at y = 2.19.
//
// Usage:
//   const SDeckLeavePose()
//   SDeckLeavePose(image: Image.network(url, fit: BoxFit.cover))
/*--------------------------------------------------------------------------*/

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import 'sdeck_character_card.dart';

//------------------------------- SDeckLeavePose ---------------------------//
class SDeckLeavePose extends StatelessWidget {
  // Painted size of the component (limbs.svg root size).
  static const double width = 122;
  static const double height = 77;

  static const String _limbsAsset = 'assets/characters/leave_pose/limbs.svg';

  // Card centre in painted coordinates and its Figma rotation (-4.99deg).
  static const double _cardCenterX = 54.77;
  static const double _cardCenterY = 38.19;
  static const double _cardAngle = -4.99 * math.pi / 180;

  // Face of the card. Null uses the warm off-white empty face.
  final Widget? image;

  const SDeckLeavePose({super.key, this.image});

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
