/*--------------------------- onboarding_assets.dart -------------------------*/
// Onboarding LM/DM raster asset registry.
//
// Banner art (Email, Password, Forgot Password) is 1536×384, the same 4:1
// ratio as the Figma 370×92 slot. Password and Forgot Password dark files are
// exported as `LM-1.png`.
// Opening and the Comedy Tip are square. Unable to Continue is 2:1
// (Figma 370×185). Loading is the 64×64 redirect mark.
//
// Decline Friend and the six No Profile Pic colors are not in this registry.
// Decline Friend belongs to Social. The profile-pic files are color variants,
// not a light/dark pair.
//
// Usage:
//   SDeckVisualPlaceholder(asset: SDeckOnboardingAssets.email)
/*--------------------------------------------------------------------------*/

import 'sdeck_themed_asset.dart';

//========================== SDeckOnboardingAssets ===========================//
class SDeckOnboardingAssets {
  SDeckOnboardingAssets._();

  static const String _dir = 'assets/Onboarding';

  static const SDeckThemedAsset opening = SDeckThemedAsset.shared(
    '$_dir/Opening LM&DM.png',
    frameWidth: 370,
    frameHeight: 370,
  );

  static const SDeckThemedAsset email = SDeckThemedAsset(
    light: '$_dir/Email LM.png',
    dark: '$_dir/Email DM.png',
    frameWidth: 1536,
    frameHeight: 384,
  );

  // Dark export is named LM-1.
  static const SDeckThemedAsset password = SDeckThemedAsset(
    light: '$_dir/Password LM.png',
    dark: '$_dir/Password LM-1.png',
    frameWidth: 1536,
    frameHeight: 384,
  );

  // Dark export is named LM-1.
  static const SDeckThemedAsset forgotPassword = SDeckThemedAsset(
    light: '$_dir/Forgot Password LM.png',
    dark: '$_dir/Forgot Password LM-1.png',
    frameWidth: 1536,
    frameHeight: 384,
  );

  static const SDeckThemedAsset unableToContinue = SDeckThemedAsset.shared(
    '$_dir/Unable to Continue LM&DM.png',
    frameWidth: 370,
    frameHeight: 185,
  );

  static const SDeckThemedAsset loading = SDeckThemedAsset.shared(
    '$_dir/Loading LM&DM.png',
    frameWidth: 64,
    frameHeight: 64,
  );

  static const SDeckThemedAsset profileCardComedyTip = SDeckThemedAsset.shared(
    '$_dir/Profile Card Comedy Tip LM&DM.png',
    frameWidth: 96,
    frameHeight: 96,
  );

  /// Wired onboarding artwork. Used by the themed-asset integrity test.
  static const List<SDeckThemedAsset> all = <SDeckThemedAsset>[
    opening,
    email,
    password,
    forgotPassword,
    unableToContinue,
    loading,
    profileCardComedyTip,
  ];
}
