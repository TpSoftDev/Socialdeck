/*----------------------------- promptd_assets.dart --------------------------*/
// Prompt'd LM/DM raster assets for the checkers that already exist in the
// game screens.
//
// Squares are 1536×1536 (Figma 370×370). Wide bands are 1536×768 (2:1).
// Leaderboards are 1536×384 (4:1). Round 3 files are spelled "Tounament".
// Leaderboards Final dark is exported as `LM-1.png`.
//
// Usage:
//   SDeckVisualPlaceholder(asset: SDeckPromptdAssets.opening)
/*--------------------------------------------------------------------------*/

import 'sdeck_themed_asset.dart';

//============================ SDeckPromptdAssets ============================//
class SDeckPromptdAssets {
  SDeckPromptdAssets._();

  static const String _dir = 'assets/Promptd';

  static const SDeckThemedAsset opening = SDeckThemedAsset.shared(
    "$_dir/Prompt'd Opening LM&DM.png",
    frameWidth: 370,
    frameHeight: 370,
  );

  static const SDeckThemedAsset letsGetPrompting = SDeckThemedAsset.shared(
    '$_dir/Lets Get Prompting LM&DM.png',
    frameWidth: 370,
    frameHeight: 370,
  );

  static const SDeckThemedAsset rulesTutorial = SDeckThemedAsset.shared(
    '$_dir/Rules Tutorial LM&DM.png',
    frameWidth: 370,
    frameHeight: 370,
  );

  static const SDeckThemedAsset getPromptTutorial = SDeckThemedAsset.shared(
    '$_dir/Get Prompt Tutorial LM&DM.png',
    frameWidth: 370,
    frameHeight: 370,
  );

  static const SDeckThemedAsset matchCardTutorial = SDeckThemedAsset.shared(
    '$_dir/Match A Card Tutorial LM&DM.png',
    frameWidth: 370,
    frameHeight: 370,
  );

  static const SDeckThemedAsset votingTutorial = SDeckThemedAsset.shared(
    '$_dir/Voting Tutorial LM&DM.png',
    frameWidth: 370,
    frameHeight: 370,
  );

  static const SDeckThemedAsset climbLeaderboardTutorial = SDeckThemedAsset(
    light: '$_dir/Climb Leaderboard Tutorial LM.png',
    dark: '$_dir/Climb Leaderboard Tutorial DM.png',
    frameWidth: 370,
    frameHeight: 370,
  );

  /// Dark export has not landed.
  static const SDeckThemedAsset finalTournamentTutorial =
      SDeckThemedAsset.pendingDark(
    '$_dir/Final Tournament Tutorial LM.png',
    frameWidth: 370,
    frameHeight: 370,
  );

  static const SDeckThemedAsset round1 = SDeckThemedAsset(
    light: '$_dir/Round 1 LM.png',
    dark: '$_dir/Round 1 DM.png',
    frameWidth: 370,
    frameHeight: 370,
  );

  static const SDeckThemedAsset round2 = SDeckThemedAsset(
    light: '$_dir/Round 2 LM.png',
    dark: '$_dir/Round 2 DM.png',
    frameWidth: 370,
    frameHeight: 370,
  );

  /// Filename keeps the source spelling "Tounament".
  static const SDeckThemedAsset round3 = SDeckThemedAsset(
    light: '$_dir/Round 3 Tounament LM.png',
    dark: '$_dir/Round 3 Tounament DM.png',
    frameWidth: 370,
    frameHeight: 370,
  );

  static const SDeckThemedAsset upAgainstRound1 = SDeckThemedAsset.shared(
    '$_dir/Up Against Round 1 LM&DM.png',
    frameWidth: 370,
    frameHeight: 185,
  );

  static const SDeckThemedAsset upAgainstRound2 = SDeckThemedAsset.shared(
    '$_dir/Up Against Round 2 LM&DM.png',
    frameWidth: 370,
    frameHeight: 185,
  );

  static const SDeckThemedAsset upAgainstRound3 = SDeckThemedAsset.shared(
    '$_dir/Up Against Round 3 LM&DM.png',
    frameWidth: 370,
    frameHeight: 185,
  );

  static const SDeckThemedAsset promptReveal = SDeckThemedAsset.shared(
    '$_dir/Prompt Reveal LM&DM.png',
    frameWidth: 370,
    frameHeight: 185,
  );

  static const SDeckThemedAsset chooseCard = SDeckThemedAsset.shared(
    '$_dir/Choose Card LM&DM.png',
    frameWidth: 370,
    frameHeight: 370,
  );

  static const SDeckThemedAsset cardReveal = SDeckThemedAsset.shared(
    '$_dir/Card Reveal LM&DM.png',
    frameWidth: 370,
    frameHeight: 185,
  );

  static const SDeckThemedAsset votingTime = SDeckThemedAsset(
    light: '$_dir/Voting Time LM.png',
    dark: '$_dir/Voting Time DM.png',
    frameWidth: 370,
    frameHeight: 370,
  );

  static const SDeckThemedAsset gameOver = SDeckThemedAsset.shared(
    '$_dir/Game Over LM&DM.png',
    frameWidth: 370,
    frameHeight: 370,
  );

  static const SDeckThemedAsset conclusion = SDeckThemedAsset.shared(
    '$_dir/Conclusion LM&DM.png',
    frameWidth: 370,
    frameHeight: 185,
  );

  /// Dark export has not landed.
  static const SDeckThemedAsset leaderboardsRound1 = SDeckThemedAsset.pendingDark(
    '$_dir/Leaderboards Round 1 LM.png',
    frameWidth: 1536,
    frameHeight: 384,
  );

  /// Dark export has not landed.
  static const SDeckThemedAsset leaderboardsRound2 = SDeckThemedAsset.pendingDark(
    '$_dir/Leaderboards Round 2 LM.png',
    frameWidth: 1536,
    frameHeight: 384,
  );

  /// Dark export is named LM-1.
  static const SDeckThemedAsset leaderboardsFinal = SDeckThemedAsset(
    light: '$_dir/Leaderboards Final LM.png',
    dark: '$_dir/Leaderboards Final LM-1.png',
    frameWidth: 1536,
    frameHeight: 384,
  );

  /// Square art for a round title such as "Round 1".
  static SDeckThemedAsset roundFor(String title) {
    if (title.contains('3')) return round3;
    if (title.contains('2')) return round2;
    return round1;
  }

  /// Wide "you are up against" art for that round.
  static SDeckThemedAsset upAgainstFor(String title) {
    if (title.contains('3')) return upAgainstRound3;
    if (title.contains('2')) return upAgainstRound2;
    return upAgainstRound1;
  }

  /// Banner above the standings rows. Round 3 has no file of its own.
  static SDeckThemedAsset? leaderboardFor(String round) {
    final String label = round.toLowerCase();
    if (label.contains('final')) return leaderboardsFinal;
    if (label.contains('2')) return leaderboardsRound2;
    if (label.contains('3')) return null;
    return leaderboardsRound1;
  }

  /// Tutorial square for the script title shown on that slide.
  static SDeckThemedAsset? tutorialFor(String title) {
    switch (title) {
      case 'Here are the rules...':
        return rulesTutorial;
      case 'You get a prompt.':
        return getPromptTutorial;
      case 'Match it with a card.':
        return matchCardTutorial;
      case 'Vote for your favorites.':
        return votingTutorial;
      case 'Climb the leaderboard.':
        return climbLeaderboardTutorial;
      case 'Final Tournament':
        return finalTournamentTutorial;
      case "Let's get prompting!":
        return letsGetPrompting;
      default:
        return null;
    }
  }

  /// Art wired into a Prompt'd screen. Used by the themed-asset integrity test.
  static const List<SDeckThemedAsset> all = <SDeckThemedAsset>[
    opening,
    letsGetPrompting,
    rulesTutorial,
    getPromptTutorial,
    matchCardTutorial,
    votingTutorial,
    climbLeaderboardTutorial,
    finalTournamentTutorial,
    round1,
    round2,
    round3,
    upAgainstRound1,
    upAgainstRound2,
    upAgainstRound3,
    promptReveal,
    chooseCard,
    cardReveal,
    votingTime,
    gameOver,
    conclusion,
    leaderboardsRound1,
    leaderboardsRound2,
    leaderboardsFinal,
  ];
}
