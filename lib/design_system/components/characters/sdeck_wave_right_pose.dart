/*----------------------- sdeck_wave_right_pose.dart -------------------------*/
// playerCard, variant "playerCardWaveRight" (Figma node 8055:2570).
// A 128 x 128 frame: the card raises its left hand to wave, with the right
// arm hanging at its side and both legs below.
//
// limbs.svg is the Figma export of the whole frame with the card taken out,
// so every limb keeps its exact rotation and position. The card is drawn on
// top in Flutter, the same paint order as Figma, so the face can take a
// different image per player.
//
// Usage:
//   const SDeckWaveRightPose()
//   SDeckWaveRightPose(image: Image.asset(path, fit: BoxFit.cover))
/*--------------------------------------------------------------------------*/

import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import 'sdeck_character_card.dart';

//------------------------------- SDeckWaveRightPose -----------------------//
class SDeckWaveRightPose extends StatelessWidget {
  // Figma frame size.
  static const double size = 128;

  static const String _limbsAsset =
      'assets/characters/wave_right_pose/limbs.svg';

  // Card position inside the frame (Figma "playingCard (Rive)").
  static const double _cardLeft = 36.823;
  static const double _cardTop = 23.227;

  // Face of the card. Null uses the warm off-white empty face.
  final Widget? image;

  const SDeckWaveRightPose({super.key, this.image});

  //*************************** Build Method ******************************//
  @override
  Widget build(BuildContext context) {
    return SizedBox.square(
      dimension: size,
      child: Stack(
        children: [
          SvgPicture.asset(_limbsAsset, width: size, height: size),
          Positioned(
            left: _cardLeft,
            top: _cardTop,
            width: SDeckCharacterCard.width,
            height: SDeckCharacterCard.height,
            child: SDeckCharacterCard(image: image),
          ),
        ],
      ),
    );
  }
}
