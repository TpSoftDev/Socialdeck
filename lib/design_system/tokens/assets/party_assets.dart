/*----------------------------- party_assets.dart ----------------------------*/
// Party module LM/DM raster asset registry (34 Figma Polished artworks:
// 32 LM/DM pairs + 2 shared LM&DM files).
//
// Filename quirks documented across the four asset folders:
//   - assets/Party/pickSevenCardsStaticLM.png & DM.png: no space before suffix.
//   - assets/Party/Im Ready LM&DM.png & Prompts Complete LM&DM.png: shared files.
//   - assets/Party/Kick Player.png: orphan duplicate of Kick Player DM.png.
//   - Future modules: normalize Decks/Quick Pics LM-1.png (is DM),
//     Promptd/Leaderboards Final LM-1.png (is DM), Promptd/Round 3 Tounament,
//     and Social/Decline Friend DMpng.png when adding their registries.
//
// Usage:
//   SDeckVisualPlaceholder(asset: SDeckPartyAssets.gameCode)
/*--------------------------------------------------------------------------*/

import 'package:flutter/material.dart';

import 'sdeck_themed_asset.dart';

//============================ SDeckPartyAssets ==============================//
class SDeckPartyAssets {
  SDeckPartyAssets._();

  static const String _dir = 'assets/Party';

  //*************************** Lobby & Invite *******************************//
  // Game Code file is 1320×366. The frame matches that file.
  static const SDeckThemedAsset gameCode = SDeckThemedAsset(
    light: '$_dir/Game Code LM.png',
    dark: '$_dir/Game Code DM.png',
    frameWidth: 1320,
    frameHeight: 366,
  );

  // Quirk: camelCase filename with no space before LM/DM suffix.
  // Large lobby card. Figma largeImageTarget is 370×128.
  static const SDeckThemedAsset pickSevenCards = SDeckThemedAsset(
    light: '$_dir/pickSevenCardsStaticLM.png',
    dark: '$_dir/pickSevenCardsStaticDM.png',
    frameWidth: 370,
    frameHeight: 128,
  );

  static const SDeckThemedAsset imReady = SDeckThemedAsset.shared(
    '$_dir/Im Ready LM&DM.png',
    frameWidth: 1,
    frameHeight: 1,
  );

  // Your Party row. File is 1320×252. Characters sit on the right.
  static const SDeckThemedAsset yourParty = SDeckThemedAsset(
    light: '$_dir/Player_Or_Your_Party_LM.png',
    dark: '$_dir/Player_Or_Your_Party_DM.png',
    frameWidth: 370,
    frameHeight: 84,
    alignment: Alignment.centerRight,
  );

  //*************************** Card Pick — Lobby Large **********************//
  static const SDeckThemedAsset singleDeckLarge = SDeckThemedAsset(
    light: '$_dir/Single Deck Large LM.png',
    dark: '$_dir/Single Deck Large DM.png',
    frameWidth: 370,
    frameHeight: 128,
  );

  static const SDeckThemedAsset freeToChooseLarge = SDeckThemedAsset(
    light: '$_dir/Free to Choose Large LM.png',
    dark: '$_dir/Free to Choose Large DM.png',
    frameWidth: 370,
    frameHeight: 128,
  );

  static const SDeckThemedAsset cameraRollLarge = SDeckThemedAsset(
    light: '$_dir/Camera Roll Large LM.png',
    dark: '$_dir/Camera Roll Large DM.png',
    frameWidth: 370,
    frameHeight: 128,
  );

  //*************************** Card Pick — Sheet Compact ********************//
  static const SDeckThemedAsset singleDeck = SDeckThemedAsset(
    light: '$_dir/Single Deck LM.png',
    dark: '$_dir/Single Deck DM.png',
    frameWidth: 370,
    frameHeight: 84,
    alignment: Alignment.centerRight,
  );

  static const SDeckThemedAsset freeToChoose = SDeckThemedAsset(
    light: '$_dir/Free to Choose LM.png',
    dark: '$_dir/Free to Choose DM.png',
    frameWidth: 370,
    frameHeight: 84,
    alignment: Alignment.centerRight,
  );

  static const SDeckThemedAsset cameraRoll = SDeckThemedAsset(
    light: '$_dir/Camera Roll LM.png',
    dark: '$_dir/Camera Roll DM.png',
    frameWidth: 370,
    frameHeight: 84,
    alignment: Alignment.centerRight,
  );

  //*************************** Game Library *********************************//
  // Game library card. Figma gameTarget is about 4.35:1, capped at 435.
  static const SDeckThemedAsset promptdPreview = SDeckThemedAsset(
    light: "$_dir/Prompt'd Preview LM.png",
    dark: "$_dir/Prompt'd Preview DM.png",
    frameWidth: 435,
    frameHeight: 100,
    alignment: Alignment.centerRight,
  );

  static const SDeckThemedAsset gamesComingSoon = SDeckThemedAsset(
    light: '$_dir/Games Coming Soon LM.png',
    dark: '$_dir/Games Coming Soon DM.png',
    frameWidth: 370,
    frameHeight: 185,
  );

  //*************************** Play Prompt'd Sheet **************************//
  static const SDeckThemedAsset normalFunny = SDeckThemedAsset(
    light: '$_dir/Normal Funny LM.png',
    dark: '$_dir/Normal Funny DM.png',
    frameWidth: 370,
    frameHeight: 84,
    alignment: Alignment.centerRight,
  );

  static const SDeckThemedAsset customAi = SDeckThemedAsset(
    light: '$_dir/Custom AI LM.png',
    dark: '$_dir/Custom AI DM.png',
    frameWidth: 370,
    frameHeight: 84,
    alignment: Alignment.centerRight,
  );

  //*************************** Custom AI Setup — Heroes *********************//
  static const SDeckThemedAsset playingWith = SDeckThemedAsset(
    light: '$_dir/Playing With LM.png',
    dark: '$_dir/Playing With DM.png',
    frameWidth: 370,
    frameHeight: 92.5,
  );

  static const SDeckThemedAsset topics = SDeckThemedAsset(
    light: '$_dir/Topics LM.png',
    dark: '$_dir/Topics DM.png',
    frameWidth: 370,
    frameHeight: 92.5,
  );

  static const SDeckThemedAsset howFar = SDeckThemedAsset(
    light: '$_dir/How Far LM.png',
    dark: '$_dir/How Far DM.png',
    frameWidth: 370,
    frameHeight: 92.5,
  );

  static const SDeckThemedAsset exampleLook = SDeckThemedAsset(
    light: '$_dir/Example Look LM.png',
    dark: '$_dir/Example Look DM.png',
    frameWidth: 370,
    frameHeight: 185,
  );

  //*************************** Custom AI Setup — Spice Cards ****************//
  static const SDeckThemedAsset lightTakeSfw = SDeckThemedAsset(
    light: '$_dir/Light Take SFW LM.png',
    dark: '$_dir/Light Take SFW DM.png',
    frameWidth: 370,
    frameHeight: 84,
    alignment: Alignment.centerRight,
  );

  static const SDeckThemedAsset normalTake = SDeckThemedAsset(
    light: '$_dir/Normal Take LM.png',
    dark: '$_dir/Normal Take DM.png',
    frameWidth: 370,
    frameHeight: 84,
    alignment: Alignment.centerRight,
  );

  static const SDeckThemedAsset unhingedTakeNsfw = SDeckThemedAsset(
    light: '$_dir/Unhinged Take NSFW LM.png',
    dark: '$_dir/Unhinged Take NSFW DM.png',
    frameWidth: 370,
    frameHeight: 84,
    alignment: Alignment.centerRight,
  );

  //*************************** Custom AI Setup — Status *********************//
  static const SDeckThemedAsset generatingPrompts = SDeckThemedAsset(
    light: '$_dir/Generating Prompts LM.png',
    dark: '$_dir/Generating Prompts DM.png',
    frameWidth: 370,
    frameHeight: 185,
  );

  static const SDeckThemedAsset finalizing = SDeckThemedAsset(
    light: '$_dir/Finalizing LM.png',
    dark: '$_dir/Finalizing DM.png',
    frameWidth: 370,
    frameHeight: 185,
  );

  static const SDeckThemedAsset promptsComplete = SDeckThemedAsset.shared(
    '$_dir/Prompts Complete LM&DM.png',
    frameWidth: 1,
    frameHeight: 1,
  );

  //*************************** Dialogs **************************************//
  static const SDeckThemedAsset leaveGame = SDeckThemedAsset(
    light: '$_dir/Leave Game LM.png',
    dark: '$_dir/Leave Game DM.png',
    frameWidth: 1155,
    frameHeight: 384,
  );

  static const SDeckThemedAsset disbandGame = SDeckThemedAsset(
    light: '$_dir/Disband Game LM.png',
    dark: '$_dir/Disband Game DM.png',
    frameWidth: 1155,
    frameHeight: 384,
  );

  static const SDeckThemedAsset kickPlayer = SDeckThemedAsset(
    light: '$_dir/Kick Player LM.png',
    dark: '$_dir/Kick Player DM.png',
    frameWidth: 1155,
    frameHeight: 384,
  );

  static const SDeckThemedAsset changeName = SDeckThemedAsset(
    light: '$_dir/Change Name LM.png',
    dark: '$_dir/Change Name DM.png',
    frameWidth: 1155,
    frameHeight: 384,
  );

  //*************************** View Profile Banners *************************//
  // TODO(assets): Consolidate these 6 View Profile pairs (currently duplicated
  // in assets/Party/ and assets/Social/) into assets/Shared/ + SDeckSharedAssets.
  static const SDeckThemedAsset viewProfileBrightCoral = SDeckThemedAsset(
    light: '$_dir/Bright Coral View Profile LM.png',
    dark: '$_dir/Bright Coral View Profile DM.png',
    frameWidth: 1320,
    frameHeight: 246,
  );

  static const SDeckThemedAsset viewProfileLavender = SDeckThemedAsset(
    light: '$_dir/Lavender View Profile LM.png',
    dark: '$_dir/Lavender View Profile DM.png',
    frameWidth: 1320,
    frameHeight: 246,
  );

  static const SDeckThemedAsset viewProfileMintGreen = SDeckThemedAsset(
    light: '$_dir/Mint Green View Profile LM.png',
    dark: '$_dir/Mint Green View Profile DM.png',
    frameWidth: 1320,
    frameHeight: 246,
  );

  static const SDeckThemedAsset viewProfileSkyBlue = SDeckThemedAsset(
    light: '$_dir/Sky Blue View Profile LM.png',
    dark: '$_dir/Sky Blue View Profile DM.png',
    frameWidth: 1320,
    frameHeight: 246,
  );

  static const SDeckThemedAsset viewProfileTangerine = SDeckThemedAsset(
    light: '$_dir/Tangerine View Profile LM.png',
    dark: '$_dir/Tangerine View Profile DM.png',
    frameWidth: 1320,
    frameHeight: 246,
  );

  static const SDeckThemedAsset viewProfileVibrantYellow = SDeckThemedAsset(
    light: '$_dir/Vibrant Yellow View Profile LM.png',
    dark: '$_dir/Vibrant Yellow View Profile DM.png',
    frameWidth: 1320,
    frameHeight: 246,
  );

  //*************************** Registry List ********************************//
  /// All 34 Party artworks (32 LM/DM pairs + 2 shared LM&DM files) used by
  /// `test/design_system/themed_assets_test.dart` for disk & orphan checks.
  static const List<SDeckThemedAsset> all = <SDeckThemedAsset>[
    gameCode,
    pickSevenCards,
    imReady,
    yourParty,
    singleDeckLarge,
    freeToChooseLarge,
    cameraRollLarge,
    singleDeck,
    freeToChoose,
    cameraRoll,
    promptdPreview,
    gamesComingSoon,
    normalFunny,
    customAi,
    playingWith,
    topics,
    howFar,
    exampleLook,
    lightTakeSfw,
    normalTake,
    unhingedTakeNsfw,
    generatingPrompts,
    finalizing,
    promptsComplete,
    leaveGame,
    disbandGame,
    kickPlayer,
    changeName,
    viewProfileBrightCoral,
    viewProfileLavender,
    viewProfileMintGreen,
    viewProfileSkyBlue,
    viewProfileTangerine,
    viewProfileVibrantYellow,
  ];
}
