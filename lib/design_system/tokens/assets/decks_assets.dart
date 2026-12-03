/*------------------------------ decks_assets.dart ---------------------------*/
// Decks LM/DM raster assets that already have a checker in the current screens.
//
// Empty states are 1536×768, the same 2:1 ratio as the Figma 370×185 block.
// Quick Pics is the 370×84 row. Its dark file is exported as `LM-1.png`,
// and the character sits on the right.
//
// Usage:
//   SDeckVisualPlaceholder(asset: SDeckDecksAssets.createFirstDeck)
/*--------------------------------------------------------------------------*/

import 'package:flutter/material.dart';

import 'sdeck_themed_asset.dart';

//============================= SDeckDecksAssets =============================//
class SDeckDecksAssets {
  SDeckDecksAssets._();

  static const String _dir = 'assets/Decks';

  static const SDeckThemedAsset createFirstDeck = SDeckThemedAsset(
    light: '$_dir/Create First Deck LM.png',
    dark: '$_dir/Create First Deck DM.png',
    frameWidth: 370,
    frameHeight: 185,
  );

  static const SDeckThemedAsset saveCardForLater = SDeckThemedAsset(
    light: '$_dir/Save Card for Later LM.png',
    dark: '$_dir/Save Card for Later DM.png',
    frameWidth: 370,
    frameHeight: 185,
  );

  static const SDeckThemedAsset addCards = SDeckThemedAsset(
    light: '$_dir/Add Cards LM.png',
    dark: '$_dir/Add Cards DM.png',
    frameWidth: 370,
    frameHeight: 185,
  );

  // Dark export is named LM-1. Figma row is 370×84, character on the right.
  static const SDeckThemedAsset quickPics = SDeckThemedAsset(
    light: '$_dir/Quick Pics LM.png',
    dark: '$_dir/Quick Pics LM-1.png',
    frameWidth: 370,
    frameHeight: 84,
    alignment: Alignment.centerRight,
  );

  /// Wired Decks artwork. Used by the themed-asset integrity test.
  static const List<SDeckThemedAsset> all = <SDeckThemedAsset>[
    createFirstDeck,
    saveCardForLater,
    addCards,
    quickPics,
  ];
}
