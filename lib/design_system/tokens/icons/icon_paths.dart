/*------------------------------- icon_paths.dart -----------------------------*/
// Icon path tokens provide centralized paths to all SVG icons and image assets
// used throughout the design system. Icons are monochrome and color-agnostic—
// colors are applied via ThemeExtensions at the component level.
//
// Icons are organized into categories: stroke (outline style), fill (solid
// style), and misc (special purpose icons like brand logos and social auth).
//
// Usage: SDeckIcons(SDeckIcon.home, size: SDeckSize.size24, color: context.component.iconPrimary)
/*--------------------------------------------------------------------------*/

//------------------------------- SDeckIcon ------------------------------//
class SDeckIcon {
  SDeckIcon._();

  //*************************** Primary Stroke Icons **************************//
  static const String redo = "assets/icons/stroke/Redo.svg";
  static const String settings = "assets/icons/stroke/Settings.svg";
  static const String star = "assets/icons/stroke/Star.svg";
  static const String megaphone = "assets/icons/stroke/Megaphone.svg";
  static const String more = "assets/icons/stroke/More.svg";
  static const String placeholder = "assets/icons/stroke/Placeholder.svg";
  static const String store = "assets/icons/stroke/Store.svg";
  static const String player = "assets/icons/stroke/Player.svg";
  static const String home = "assets/icons/stroke/Home.svg";
  static const String edit = "assets/icons/stroke/Edit.svg";
  static const String upChevron = "assets/icons/stroke/Up Chevron.svg";
  static const String downChevron = "assets/icons/stroke/Down Chevron.svg";
  static const String leftChevron = "assets/icons/stroke/Left Chevron.svg";
  static const String rightChevron = "assets/icons/stroke/Right Chevron.svg";
  static const String x = "assets/icons/stroke/X.svg";
  static const String leave = "assets/icons/stroke/Leave.svg";
  static const String clock = "assets/icons/stroke/Clock.svg";
  static const String mail = "assets/icons/stroke/Mail.svg";
  static const String trash = "assets/icons/stroke/Trash.svg";
  static const String rightArrow = "assets/icons/stroke/Right Arrow.svg";
  static const String crown = "assets/icons/stroke/Crown.svg";
  static const String playHollow = "assets/icons/stroke/Play Hollow.svg";
  static const String closedEye = "assets/icons/stroke/Closed Eye.svg";
  static const String eye = "assets/icons/stroke/Eye.svg";
  static const String information = "assets/icons/stroke/Information.svg";
  static const String search = "assets/icons/stroke/Search.svg";
  static const String grid = "assets/icons/stroke/Grid.svg";
  static const String camera = "assets/icons/stroke/Camera.svg";
  static const String addFriend = "assets/icons/stroke/Add Friend.svg";
  static const String plus = "assets/icons/stroke/Plus.svg";
  static const String pinchAdjust = "assets/icons/stroke/Pinch Adjust.svg";
  static const String list = "assets/icons/stroke/List.svg";
  static const String cards = "assets/icons/stroke/Cards.svg";
  static const String friends = "assets/icons/stroke/Friends.svg";
  static const String socialdeckLogo = "assets/icons/stroke/Socialdeck Logo.svg";

  //*************************** Fill Icons **********************************//
  static const String deckFill = "assets/icons/fill/Deck.svg";
  static const String friendsFill = "assets/icons/fill/Friends.svg";
  static const String homeFill = "assets/icons/fill/Home.svg";
  static const String mailFill = "assets/icons/fill/Mail.svg";
  static const String settingsFill = "assets/icons/fill/Settings.svg";

  //*************************** Misc. Icons ********************************//
  static const String delete = "assets/icons/misc/Delete.svg";
  static const String checkCircle = "assets/icons/misc/Check Circle.svg";
  static const String apple = "assets/icons/misc/Apple.svg";
  static const String google = "assets/icons/misc/Google.svg";
  static const String wordmark = "assets/icons/misc/Wordmark.svg";
  static const String promptdSticker = "assets/icons/misc/promptd.png";

  //*************************** Background Patterns ****************************//
  /// 1536×384 (4:1) seamless checker. Matches the wide party banner frames so
  /// [BoxFit.contain] fills them. The old 256×256 square remains at
  /// assets/backgrounds/checkered-background.png and is no longer referenced.
  static const String checkeredBackground = "assets/Shared/checkered-placeholder.png";
}
