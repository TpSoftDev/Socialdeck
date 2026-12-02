/*------------------------------ home_assets.dart ----------------------------*/
// Home module LM/DM raster asset registry.
//
// Wide target cards (Create Party, Join a Party, Home Tutorial) are 1320×252.
// What's New is the tall carousel artwork (1320×1536).
// Leave Game and Game Code are dialog-sized and duplicate the Party folder
// pairs already wired through SDeckPartyAssets.
//
// Usage:
//   SDeckVisualPlaceholder(asset: SDeckHomeAssets.whatsNew)
/*--------------------------------------------------------------------------*/

import 'package:flutter/material.dart';

import 'sdeck_themed_asset.dart';

//============================= SDeckHomeAssets ==============================//
class SDeckHomeAssets {
  SDeckHomeAssets._();

  static const String _dir = 'assets/Home';

  // Figma What's New carousel is 370×454.
  static const SDeckThemedAsset whatsNew = SDeckThemedAsset(
    light: '$_dir/Whats New LM.png',
    dark: '$_dir/Whats New DM.png',
    frameWidth: 370,
    frameHeight: 454,
  );

  // Figma imageTarget row is 370×84, artwork on the right.
  static const SDeckThemedAsset createParty = SDeckThemedAsset(
    light: '$_dir/Create Party LM.png',
    dark: '$_dir/Create Party DM.png',
    frameWidth: 370,
    frameHeight: 84,
    alignment: Alignment.centerRight,
  );

  static const SDeckThemedAsset joinParty = SDeckThemedAsset(
    light: '$_dir/Join Party LM.png',
    dark: '$_dir/Join Party DM.png',
    frameWidth: 370,
    frameHeight: 84,
    alignment: Alignment.centerRight,
  );

  static const SDeckThemedAsset homeTutorial = SDeckThemedAsset(
    light: '$_dir/Home Tutorial LM.png',
    dark: '$_dir/Home Tutorial DM.png',
    frameWidth: 370,
    frameHeight: 84,
    alignment: Alignment.centerRight,
  );

  static const SDeckThemedAsset leaveGame = SDeckThemedAsset(
    light: '$_dir/Leave Game LM.png',
    dark: '$_dir/Leave Game DM.png',
    frameWidth: 1155,
    frameHeight: 384,
  );

  static const SDeckThemedAsset gameCode = SDeckThemedAsset(
    light: '$_dir/Game Code LM.png',
    dark: '$_dir/Game Code DM.png',
    frameWidth: 1155,
    frameHeight: 366,
  );

  /// All 6 Home LM/DM pairs. Used by the themed-asset integrity test.
  static const List<SDeckThemedAsset> all = <SDeckThemedAsset>[
    whatsNew,
    createParty,
    joinParty,
    homeTutorial,
    leaveGame,
    gameCode,
  ];
}
