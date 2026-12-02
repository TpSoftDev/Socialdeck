/*------------------------ sdeck_character_card.dart -------------------------*/
// The playerCard body shared by every character pose (Figma
// "playingCard (Rive)"). It is drawn in Flutter, not exported, so each player
// can have their own face image.
//
// Usage (inside a pose, sized by its parent):
//   SDeckCharacterCard(image: Image.asset(path, fit: BoxFit.cover))
/*--------------------------------------------------------------------------*/

import 'package:flutter/material.dart';

import '../../tokens/colors/index.dart';

//------------------------------- SDeckCharacterCard -----------------------//
class SDeckCharacterCard extends StatelessWidget {
  // Figma size of the card at pose scale.
  static const double width = 53.538;
  static const double height = 72;

  // Face of the card. Null uses the warm off-white empty face.
  // Pass a widget that expands, such as an Image with BoxFit.cover.
  final Widget? image;

  const SDeckCharacterCard({super.key, this.image});

  // Figma: padding 3.692, outer radius 7.385, inner radius 3.692.
  static const double _padding = 3.692;
  static const double _outerRadius = 7.385;
  static const double _innerRadius = 3.692;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: context.component.playingCardTrim,
        borderRadius: BorderRadius.circular(_outerRadius),
      ),
      child: Padding(
        padding: const EdgeInsets.all(_padding),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(_innerRadius),
          child:
              image ??
              ColoredBox(
                color: SDeckBrandColors.warmOffWhite(
                  Theme.of(context).brightness,
                ),
              ),
        ),
      ),
    );
  }
}
