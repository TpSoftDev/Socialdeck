/*------------------------------ social_assets.dart --------------------------*/
// Social LM/DM raster assets that already have a checker in the current app.
//
// Find Friends is the 370×84 row. The globe sits on the right.
// Inbox is 1536×384, the same 4:1 ratio as the Figma 370×92.5 banner.
// In Game Name is the Let's Begin dialog banner (1155×384).
// Decline Friend's dark file is named `DMpng.png`.
//
// Usage:
//   SDeckVisualPlaceholder(asset: SDeckSocialAssets.findFriends)
/*--------------------------------------------------------------------------*/

import 'package:flutter/material.dart';

import 'sdeck_themed_asset.dart';

//============================= SDeckSocialAssets ============================//
class SDeckSocialAssets {
  SDeckSocialAssets._();

  static const String _dir = 'assets/Social';

  static const SDeckThemedAsset findFriends = SDeckThemedAsset(
    light: '$_dir/Find Friends LM.png',
    dark: '$_dir/Find Friends DM.png',
    frameWidth: 370,
    frameHeight: 84,
    alignment: Alignment.centerRight,
  );

  static const SDeckThemedAsset inbox = SDeckThemedAsset(
    light: '$_dir/Inbox LM.png',
    dark: '$_dir/Inbox DM.png',
    frameWidth: 1536,
    frameHeight: 384,
  );

  static const SDeckThemedAsset inGameName = SDeckThemedAsset(
    light: '$_dir/In Game Name LM.png',
    dark: '$_dir/In Game Name DM.png',
    frameWidth: 1155,
    frameHeight: 384,
  );

  // Dark export has no space or dot before png.
  static const SDeckThemedAsset declineFriend = SDeckThemedAsset(
    light: '$_dir/Decline Friend LM.png',
    dark: '$_dir/Decline Friend DMpng.png',
    frameWidth: 1155,
    frameHeight: 384,
  );

  /// Wired Social artwork, plus Decline Friend so the quirky dark path is
  /// checked on disk. Decline Friend has no screen yet.
  static const List<SDeckThemedAsset> all = <SDeckThemedAsset>[
    findFriends,
    inbox,
    inGameName,
    declineFriend,
  ];
}
