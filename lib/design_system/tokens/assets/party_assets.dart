/*----------------------------- party_assets.dart ----------------------------*/
// Party module LM/DM raster asset registry (33 Figma Polished artworks:
// 31 LM/DM pairs + 2 shared LM&DM files).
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

import 'sdeck_themed_asset.dart';

//============================ SDeckPartyAssets ==============================//
class SDeckPartyAssets {
  SDeckPartyAssets._();

  static const String _dir = 'assets/Party';

  //*************************** Lobby & Invite *******************************//
  static const SDeckThemedAsset gameCode = SDeckThemedAsset(
    light: '$_dir/Game Code LM.png',
    dark: '$_dir/Game Code DM.png',
  );

  // Quirk: camelCase filename with no space before LM/DM suffix.
  static const SDeckThemedAsset pickSevenCards = SDeckThemedAsset(
    light: '$_dir/pickSevenCardsStaticLM.png',
    dark: '$_dir/pickSevenCardsStaticDM.png',
  );

  static const SDeckThemedAsset imReady = SDeckThemedAsset.shared(
    '$_dir/Im Ready LM&DM.png',
  );

  //*************************** Card Pick — Lobby Large **********************//
  static const SDeckThemedAsset singleDeckLarge = SDeckThemedAsset(
    light: '$_dir/Single Deck Large LM.png',
    dark: '$_dir/Single Deck Large DM.png',
  );

  static const SDeckThemedAsset freeToChooseLarge = SDeckThemedAsset(
    light: '$_dir/Free to Choose Large LM.png',
    dark: '$_dir/Free to Choose Large DM.png',
  );

  static const SDeckThemedAsset randomLarge = SDeckThemedAsset(
    light: '$_dir/Random Large LM.png',
    dark: '$_dir/Random Large DM.png',
  );

  //*************************** Card Pick — Sheet Compact ********************//
  static const SDeckThemedAsset singleDeck = SDeckThemedAsset(
    light: '$_dir/Single Deck LM.png',
    dark: '$_dir/Single Deck DM.png',
  );

  static const SDeckThemedAsset freeToChoose = SDeckThemedAsset(
    light: '$_dir/Free to Choose LM.png',
    dark: '$_dir/Free to Choose DM.png',
  );

  static const SDeckThemedAsset random = SDeckThemedAsset(
    light: '$_dir/Random LM.png',
    dark: '$_dir/Random DM.png',
  );

  //*************************** Game Library *********************************//
  static const SDeckThemedAsset promptdPreview = SDeckThemedAsset(
    light: "$_dir/Prompt'd Preview LM.png",
    dark: "$_dir/Prompt'd Preview DM.png",
  );

  static const SDeckThemedAsset gamesComingSoon = SDeckThemedAsset(
    light: '$_dir/Games Coming Soon LM.png',
    dark: '$_dir/Games Coming Soon DM.png',
  );

  //*************************** Play Prompt'd Sheet **************************//
  static const SDeckThemedAsset normalFunny = SDeckThemedAsset(
    light: '$_dir/Normal Funny LM.png',
    dark: '$_dir/Normal Funny DM.png',
  );

  static const SDeckThemedAsset customAi = SDeckThemedAsset(
    light: '$_dir/Custom AI LM.png',
    dark: '$_dir/Custom AI DM.png',
  );

  //*************************** Custom AI Setup — Heroes *********************//
  static const SDeckThemedAsset playingWith = SDeckThemedAsset(
    light: '$_dir/Playing With LM.png',
    dark: '$_dir/Playing With DM.png',
  );

  static const SDeckThemedAsset topics = SDeckThemedAsset(
    light: '$_dir/Topics LM.png',
    dark: '$_dir/Topics DM.png',
  );

  static const SDeckThemedAsset howFar = SDeckThemedAsset(
    light: '$_dir/How Far LM.png',
    dark: '$_dir/How Far DM.png',
  );

  static const SDeckThemedAsset exampleLook = SDeckThemedAsset(
    light: '$_dir/Example Look LM.png',
    dark: '$_dir/Example Look DM.png',
  );

  //*************************** Custom AI Setup — Spice Cards ****************//
  static const SDeckThemedAsset lightTakeSfw = SDeckThemedAsset(
    light: '$_dir/Light Take SFW LM.png',
    dark: '$_dir/Light Take SFW DM.png',
  );

  static const SDeckThemedAsset normalTake = SDeckThemedAsset(
    light: '$_dir/Normal Take LM.png',
    dark: '$_dir/Normal Take DM.png',
  );

  static const SDeckThemedAsset unhingedTakeNsfw = SDeckThemedAsset(
    light: '$_dir/Unhinged Take NSFW LM.png',
    dark: '$_dir/Unhinged Take NSFW DM.png',
  );

  //*************************** Custom AI Setup — Status *********************//
  static const SDeckThemedAsset generatingPrompts = SDeckThemedAsset(
    light: '$_dir/Generating Prompts LM.png',
    dark: '$_dir/Generating Prompts DM.png',
  );

  static const SDeckThemedAsset finalizing = SDeckThemedAsset(
    light: '$_dir/Finalizing LM.png',
    dark: '$_dir/Finalizing DM.png',
  );

  static const SDeckThemedAsset promptsComplete = SDeckThemedAsset.shared(
    '$_dir/Prompts Complete LM&DM.png',
  );

  //*************************** Dialogs **************************************//
  static const SDeckThemedAsset leaveGame = SDeckThemedAsset(
    light: '$_dir/Leave Game LM.png',
    dark: '$_dir/Leave Game DM.png',
  );

  static const SDeckThemedAsset disbandGame = SDeckThemedAsset(
    light: '$_dir/Disband Game LM.png',
    dark: '$_dir/Disband Game DM.png',
  );

  static const SDeckThemedAsset kickPlayer = SDeckThemedAsset(
    light: '$_dir/Kick Player LM.png',
    dark: '$_dir/Kick Player DM.png',
  );

  static const SDeckThemedAsset changeName = SDeckThemedAsset(
    light: '$_dir/Change Name LM.png',
    dark: '$_dir/Change Name DM.png',
  );

  //*************************** View Profile Banners *************************//
  // TODO(assets): Consolidate these 6 View Profile pairs (currently duplicated
  // in assets/Party/ and assets/Social/) into assets/Shared/ + SDeckSharedAssets.
  static const SDeckThemedAsset viewProfileBrightCoral = SDeckThemedAsset(
    light: '$_dir/Bright Coral View Profile LM.png',
    dark: '$_dir/Bright Coral View Profile DM.png',
  );

  static const SDeckThemedAsset viewProfileLavender = SDeckThemedAsset(
    light: '$_dir/Lavender View Profile LM.png',
    dark: '$_dir/Lavender View Profile DM.png',
  );

  static const SDeckThemedAsset viewProfileMintGreen = SDeckThemedAsset(
    light: '$_dir/Mint Green View Profile LM.png',
    dark: '$_dir/Mint Green View Profile DM.png',
  );

  static const SDeckThemedAsset viewProfileSkyBlue = SDeckThemedAsset(
    light: '$_dir/Sky Blue View Profile LM.png',
    dark: '$_dir/Sky Blue View Profile DM.png',
  );

  static const SDeckThemedAsset viewProfileTangerine = SDeckThemedAsset(
    light: '$_dir/Tangerine View Profile LM.png',
    dark: '$_dir/Tangerine View Profile DM.png',
  );

  static const SDeckThemedAsset viewProfileVibrantYellow = SDeckThemedAsset(
    light: '$_dir/Vibrant Yellow View Profile LM.png',
    dark: '$_dir/Vibrant Yellow View Profile DM.png',
  );

  //*************************** Registry List ********************************//
  /// All 33 Party artworks (31 LM/DM pairs + 2 shared LM&DM files) used by
  /// `test/design_system/themed_assets_test.dart` for disk & orphan checks.
  static const List<SDeckThemedAsset> all = <SDeckThemedAsset>[
    gameCode,
    pickSevenCards,
    imReady,
    singleDeckLarge,
    freeToChooseLarge,
    randomLarge,
    singleDeck,
    freeToChoose,
    random,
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
