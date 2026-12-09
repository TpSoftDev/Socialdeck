/*-------------------- invite_sheet_page.dart -----------------------*/
// Shared Prompt'd lobby UI. Party supplies a live binding in the normal app;
// Party Dev can omit it to preview the original sample states.
//
// Custom AI (default) shows the play-style helper. Normal mode omits it —
// that is the Play Prompt'd → Normal destination.
// Serves both lobby roles: the host sees Your Options (meatballs), a player
// sees leave. Tapping your own seat opens a Change Name profile sheet.
// Either can open the invite sheet from the free seat.
//
// Assembled from existing design system components. Player seats show the
// waving playerCard (SDeckWaveRightPose) until the Rive PlayerCard lands.
/*--------------------------------------------------------------------------*/

import 'dart:async';
import 'party_lobby_binding.dart';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:socialdeck/config/routes/constants/route_constants.dart';
import 'package:socialdeck/design_system/index.dart';
import 'package:socialdeck/features/profile/presentation/widgets/user_profile_face.dart';

//------------------------------- PartyLobbyRole ------------------------------//
/// Who is looking at the lobby. Drives the top bar action and the helper copy;
/// both roles can still invite from the free seat.
enum PartyLobbyRole { host, player }

//------------------------------- PartyLobbyState -----------------------------//
/// Current setup state of the party lobby.
///
/// selectingGame:
///   Host has not selected a game yet.
///
/// creatingGame:
///   Host is currently creating/configuring the selected game. Other players
///   see the selected game's sticker and a waiting banner.
///
/// gameSelected:
///   Game setup is complete and the normal lobby helper can be shown.
enum PartyLobbyState { selectingGame, creatingGame, gameSelected }

//------------------------------- PartyPlayMode -------------------------------//
/// Prompt'd setup choice from the Play Prompt'd sheet.
/// Custom AI shows the lobbyHelper chips; Normal skips that block.
enum PartyPlayMode { normal, customAi }

//------------------------------- InviteSheetPage -----------------------------//
class InviteSheetPage extends StatefulWidget {
  const InviteSheetPage({
    super.key,
    this.live,
    this.role = PartyLobbyRole.host,
    this.playMode = PartyPlayMode.customAi,
  });

  /// When supplied, all visible lobby data and actions come from Party.
  final PartyLobbyBinding? live;
  final PartyLobbyRole role;

  /// Nullable so a hot reload of an already-mounted lobby cannot crash when
  /// this field did not exist on the previous widget instance.
  final PartyPlayMode? playMode;

  @override
  State<InviteSheetPage> createState() => _InviteSheetPageState();
}

class _InviteSheetPageState extends State<InviteSheetPage>
    with SingleTickerProviderStateMixin {
  /// Party capacity. The grid always renders this many slots.
  static const int _maxPlayers = 8;

  /// Slots per grid row, matching the Figma 4×2 layout.
  static const int _slotsPerRow = 4;

  /// Figma largeImageTarget height.
  static const double _cardsTargetHeight = 128.0;

  /// Figma topBar sticker slot height. Width follows the artwork's aspect ratio.
  static const double _stickerHeight = SDeckSize.size48;

  /// Figma lobbyHelper inner content width — keeps the chip row wrapping
  /// tightly instead of spanning the full screen.
  static const double _lobbyHelperWidth = 280.0;

  // TODO(backend): replace with the live party code from the lobby provider.
  String get _gameCode => widget.live?.code ?? '123456';

  // TODO(backend): Replace this mock lobby state with the live party state.
  //
  // Invite Sheet / Invite Sheet (Player) preview the completed Custom AI
  // lobby from Figma: Prompt'd sticker + play-style chips.
  // selectingGame / creatingGame stay in the switch for live party state.
  PartyLobbyState get _lobbyState => widget.live == null || widget.live!.gameSelected
      ? PartyLobbyState.gameSelected : PartyLobbyState.selectingGame;

  // TODO(backend): Replace with the host's in-game name from the party provider.
  String? _hostNameOverride;
  String get _hostInGameName => _hostNameOverride ?? _roster.first;

  // TODO(backend): replace with the live party roster from the lobby provider.
  // Normal Figma seats only the host. Custom AI sandbox also seats thabang
  // (owns Prompt'd → can be promoted) and bolu (does not → Promote disabled).
  static const List<String> _normalHostRoster = <String>['ethan'];
  static const List<String> _customHostRoster = <String>[
    'ethan',
    'thabang',
    'bolu',
  ];
  static const List<String> _playerRoster = <String>['ethan', 'thabang'];

  // TODO(backend): replace with the signed-in user's friends from Social.
  // Host list matches the happy-path invite sheet. The player list includes
  // eth6n (In Party) so the invite-error edge case can be exercised without
  // a live roster check.
  static const List<SDeckFriendSheetEntry> _hostFriends =
      <SDeckFriendSheetEntry>[
        SDeckFriendSheetEntry(username: 'tpsoftdev', indicatorText: 'Home'),
        SDeckFriendSheetEntry(username: 'bolu'),
        SDeckFriendSheetEntry(username: 'friend2'),
        SDeckFriendSheetEntry(username: 'friend3'),
      ];

  static const List<SDeckFriendSheetEntry> _playerFriends =
      <SDeckFriendSheetEntry>[
        SDeckFriendSheetEntry(username: 'eth6n', indicatorText: 'In Party'),
        SDeckFriendSheetEntry(username: 'bolu'),
        SDeckFriendSheetEntry(username: 'friend2'),
        SDeckFriendSheetEntry(username: 'friend3'),
      ];

  // TODO(backend): replace with the play styles chosen during party setup.
  static const List<(String, SDeckChipColor)> _playStyles =
      <(String, SDeckChipColor)>[
        ('Coworkers', SDeckChipColor.tangerine),
        ('Dark Humor', SDeckChipColor.mintGreen),
        ('Brainrot', SDeckChipColor.vibrantYellow),
      ];

  //------------------------------- Toast state ------------------------------//
  /// Drops in from above the top bar, then eases back out.
  static const Duration _toastEnterDuration = Duration(milliseconds: 320);
  static const Duration _toastExitDuration = Duration(milliseconds: 420);

  late final AnimationController _toastAnim = AnimationController(
    vsync: this,
    duration: _toastEnterDuration,
  );

  late final Animation<Offset> _toastSlide = Tween<Offset>(
    begin: const Offset(0, -1),
    end: Offset.zero,
  ).animate(
    CurvedAnimation(
      parent: _toastAnim,
      curve: SDeckMotionCurve.easeDecelerate,
      reverseCurve: SDeckMotionCurve.easeInOut,
    ),
  );

  ({SDeckToastStatus status, String title, String description})? _toast;
  final List<({SDeckToastStatus status, String title, String description})>
  _toastQueue =
      <({SDeckToastStatus status, String title, String description})>[];
  Timer? _toastDismissTimer;

  /// Guards against the `dismissed` status that `forward(from: 0)` emits, which
  /// would otherwise clear the toast as soon as it appeared.
  bool _toastAwaitingRemoval = false;

  // The starting role sets the preview identity; promotion changes permissions.
  PartyLobbyRole? _roleOverride;
  bool get _isHost => widget.live?.isHost ?? ((_roleOverride ?? widget.role) == PartyLobbyRole.host);

  /// In-game name of the signed-in user. Lazy so a hot reload cannot crash,
  /// and so Change Name can rewrite it without touching the role default.
  String? _inGameNameOverride;
  String get _selfUsername =>
      _inGameNameOverride ??=
          widget.role == PartyLobbyRole.host ? 'ethan' : 'thabang';

  /// Account username on the self profile card. Distinct from the in-game name
  /// so the party can stay anonymous in the lobby grid.
  String get _selfAccountUsername =>
      widget.role == PartyLobbyRole.host ? 'eth6n' : 'tpsoftdev';

  /// Mutable copy of the seated players. Lazily filled so a hot reload, which
  /// skips [initState], cannot leave the list uninitialized.
  List<String>? _rosterOverride;

  bool get _isCustomAi =>
      (widget.playMode ?? PartyPlayMode.customAi) == PartyPlayMode.customAi;

  List<String> get _initialRoster {
    if (widget.role == PartyLobbyRole.player) return _playerRoster;
    return _isCustomAi ? _customHostRoster : _normalHostRoster;
  }

  List<String> get _roster =>
      widget.live?.seats.map((seat) => seat.name).toList() ??
      (_rosterOverride ??= List<String>.from(_initialRoster));

  List<SDeckFriendSheetEntry> get _friends =>
      widget.role == PartyLobbyRole.host ? _hostFriends : _playerFriends;

  @override
  void dispose() {
    widget.live?.feedback?.removeListener(_liveFeedback);
    _toastAnim.removeStatusListener(_onToastAnimationStatus);
    _toastAnim.dispose();
    _toastDismissTimer?.cancel();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    _toastAnim.addStatusListener(_onToastAnimationStatus);
    widget.live?.feedback?.addListener(_liveFeedback);
  }

  void _liveFeedback() {
    final notice = widget.live?.feedback?.value;
    if (!mounted || notice == null) return;
    _enqueueToast(
      status: notice.status,
      title: notice.title,
      description: notice.description,
    );
  }

  @override
  void didUpdateWidget(covariant InviteSheetPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.live?.feedback != widget.live?.feedback) {
      oldWidget.live?.feedback?.removeListener(_liveFeedback);
      widget.live?.feedback?.addListener(_liveFeedback);
    }
  }

  //*************************** Invite Flow **********************************//
  void _openInviteSheet() {
    if (widget.live != null) {
      widget.live!.onInvite?.call((notice) {
        if (!mounted) return;
        _enqueueToast(
          status: notice.success ? SDeckToastStatus.success : SDeckToastStatus.error,
          title: notice.success ? 'Invite Sent' : 'Invite Error',
          description: notice.description,
        );
      });
      return;
    }
    showSDeckFriendSheet(
      context: context,
      gameCode: _gameCode,
      friends: _friends,
      onInvite: _onInvite,
    );
  }

  /// Invites land in the recipient's Social inbox, so the roster is unchanged
  /// until they accept. Failures (already in the party) get an error toast;
  /// anyone the mock treats as invitable still gets the success toast, queued
  /// so each one stays up for the wait-token duration.
  void _onInvite(List<String> usernames) {
    if (usernames.isEmpty) return;

    final List<String> alreadyInParty =
        usernames.where(_isAlreadyInParty).toList();
    final List<String> invited =
        usernames.where((String name) => !_isAlreadyInParty(name)).toList();

    for (final String name in alreadyInParty) {
      _enqueueToast(
        status: SDeckToastStatus.error,
        title: 'Invite Error',
        description: '$name is already in the party.',
      );
    }
    if (invited.isNotEmpty) {
      _enqueueToast(
        status: SDeckToastStatus.success,
        title: 'Invite Sent',
        description: 'It will be in their inbox in the Social tab.',
      );
    }
  }

  /// Frontend stand-in for the server's "already seated" check. Live invites
  /// should key off party membership from the backend, not this indicator.
  bool _isAlreadyInParty(String username) {
    if (_roster.contains(username)) return true;
    for (final SDeckFriendSheetEntry friend in _friends) {
      if (friend.username == username) {
        return friend.indicatorText == 'In Party';
      }
    }
    return false;
  }

  Future<void> _showHostLeavingSheet() async {
    await showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      barrierColor: const Color.fromRGBO(31, 31, 31, 0.25),
      builder: (BuildContext sheetContext) {
        return SDeckPartyLeavingBottomSheet(
          onLeaveParty: () {
            Navigator.of(sheetContext).pop();

            Future<void>.delayed(Duration.zero, () {
              if (mounted) {
                _showLeavePartyDialog();
              }
            });
          },
          onDisbandParty: () {
            Navigator.of(sheetContext).pop();

            Future<void>.delayed(Duration.zero, () {
              if (mounted) {
                _showDisbandPartyDialog();
              }
            });
          },
        );
      },
    );
  }

  /// Confirmation shown when either a host or regular player chooses to leave.
  ///
  /// Figma:
  /// Wait!
  /// [Rive PlayerCard animation]
  /// Are you sure you want to leave?
  /// [Back] [Leave]
  Future<void> _showLeavePartyDialog() async {
    final double dialogWidth =
        MediaQuery.sizeOf(context).width - 2 * SDeckSpace.margin32;

    final bool? confirmed = await showDialog<bool>(
      context: context,
      useRootNavigator: true,
      barrierDismissible: true,
      barrierColor: const Color.fromRGBO(31, 31, 31, 0.25),
      builder: (BuildContext dialogContext) {
        return Dialog(
          backgroundColor: Colors.transparent,
          insetPadding: const EdgeInsets.all(SDeckSpace.margin32),
          child: SDeckDialog(
            title: 'Wait!',
            description: 'Are you sure you want to leave?',
            content: const SDeckVisualPlaceholder(
              asset: SDeckPartyAssets.leaveGame,
              fit: BoxFit.cover,
              borderRadius: BorderRadius.zero,
            ),
            showClose: false,
            dialogWidth: dialogWidth,
            secondaryButtonText: 'Back',
            onSecondaryPressed: () {
              Navigator.of(dialogContext).pop(false);
            },
            primaryAction: SDeckSolidButton(
              text: 'Leave',
              size: SDeckButtonSize.medium,
              fullWidth: true,
              color: SDeckSolidButtonColor.brightCoral,
              onPressed: () {
                Navigator.of(dialogContext).pop(true);
              },
            ),
          ),
        );
      },
    );

    if (confirmed == true && mounted) {
      _exitLobby();
    }
  }

  /// Host-only confirmation shown after selecting "Disband Party".
  ///
  /// Figma:
  /// Wait!
  /// [Rive PlayerCard animation]
  /// Are you sure you want to disband your party?
  /// This will kick everyone from your party.
  /// [Back] [Disband]
  Future<void> _showDisbandPartyDialog() async {
    final double dialogWidth =
        MediaQuery.sizeOf(context).width - 2 * SDeckSpace.margin32;

    final bool? confirmed = await showDialog<bool>(
      context: context,
      useRootNavigator: true,
      barrierDismissible: true,
      barrierColor: const Color.fromRGBO(31, 31, 31, 0.25),
      builder: (BuildContext dialogContext) {
        Widget confirmation(bool allowed) => Dialog(
          backgroundColor: Colors.transparent,
          insetPadding: const EdgeInsets.all(SDeckSpace.margin32),
          child: SDeckDialog(
            title: 'Wait!',
            description: allowed
                ? 'Are you sure you want to disband your party? '
                'This will kick everyone from your party.'
                : 'Disband is unavailable. You must still be the host of an active party with a working connection.',
            content: const SDeckVisualPlaceholder(
              asset: SDeckPartyAssets.disbandGame,
              borderRadius: BorderRadius.zero,
            ),
            showClose: false,
            dialogWidth: dialogWidth,
            secondaryButtonText: 'Back',
            onSecondaryPressed: () {
              if (dialogContext.mounted) Navigator.of(dialogContext).pop(false);
            },
            primaryAction: SDeckSolidButton(
              text: 'Disband',
              size: SDeckButtonSize.medium,
              fullWidth: true,
              color: SDeckSolidButtonColor.brightCoral,
              enabled: allowed,
              onPressed: allowed ? () {
                if (dialogContext.mounted) Navigator.of(dialogContext).pop(true);
              } : null,
            ),
          ),
        );
        // Keep the team's dialog, but let the live adapter refresh its permission.
        return widget.live?.disbandGuard?.call(confirmation) ?? confirmation(true);
      },
    );

    if (confirmed == true && mounted) {
      if (widget.live != null) {
        widget.live!.onDisband();
      } else {
        _exitLobby();
      }
    }
  }

  //*************************** Your Options *********************************//
  /// Host meatballs. Reuses [showSDeckBottomSheet] with no close control.
  void _openYourOptions() {
    showSDeckBottomSheet(
      context: context,
      title: 'Your Options',
      showCloseButton: false,
      buttons: <Widget>[
        SDeckSolidButton(
          text: 'Game Settings',
          size: SDeckButtonSize.large,
          fullWidth: true,
          iconLocation: SDeckButtonIconLocation.left,
          iconTextGap: SDeckSpace.gap6,
          icon: SDeckIcons(
            SDeckIcon.settings,
            size: SDeckSize.size24,
            color: context.component.solidButtonIcon,
          ),
          onPressed: () {
            Navigator.of(context, rootNavigator: true).pop();
            context.push(AppPaths.promptSettingsDev, extra: widget.playMode);
          },
        ),
        SDeckOutlineButton(
          text: 'Change Name',
          size: SDeckButtonSize.large,
          fullWidth: true,
          iconLocation: SDeckButtonIconLocation.left,
          iconTextGap: SDeckSpace.gap6,
          icon: SDeckIcons(
            SDeckIcon.edit,
            size: SDeckSize.size24,
            color: context.component.outlineButtonIcon,
          ),
          onPressed: () => _closeOverlayThen(_showChangeNameDialog),
        ),
        SDeckOutlineButton(
          text: 'Leave',
          size: SDeckButtonSize.large,
          fullWidth: true,
          color: SDeckOutlineButtonColor.brightCoral,
          iconLocation: SDeckButtonIconLocation.left,
          iconTextGap: SDeckSpace.gap6,
          icon: SDeckIcons(
            SDeckIcon.leave,
            size: SDeckSize.size24,
            color: context.semantic.error,
          ),
          onPressed: () => _closeOverlayThen(_leaveParty),
        ),
      ],
    );
  }

  /// True when Leave should skip the Leave/Disband dialog and just disband:
  /// host is alone, or nobody else in the party owns a game that can host.
  bool get _shouldSkipLeaveDialog {
    if (widget.live != null) return _isHost && _roster.length <= 1;
    if (!_isHost) return false;
    if (_roster.length <= 1) return true;
    return !_roster.any(
      (String name) => name != _selfUsername && _canPromoteToHost(name),
    );
  }

  /// Host meatballs Leave, or the player's top-bar leave icon.
  void _leaveParty() {
    if (_shouldSkipLeaveDialog) {
      _exitLobby();
      return;
    }
    if (_isHost) {
      _showHostLeavingSheet();
      return;
    }
    _showPlayerLeaveDialog();
  }

  /// Player confirmation: leave this party. Disband is host-only.
  Future<void> _showPlayerLeaveDialog() async {
    final double dialogWidth =
        MediaQuery.sizeOf(context).width - 2 * SDeckSpace.margin32;

    final bool? confirmed = await showDialog<bool>(
      context: context,
      useRootNavigator: true,
      barrierDismissible: true,
      barrierColor: const Color.fromRGBO(31, 31, 31, 0.25),
      builder: (BuildContext dialogContext) {
        return Dialog(
          backgroundColor: Colors.transparent,
          insetPadding: const EdgeInsets.all(SDeckSpace.margin32),
          child: SDeckDialog(
            title: 'Leave Party',
            description: 'Are you sure you want to leave your current party?',
            content: const SDeckVisualPlaceholder(
              asset: SDeckPartyAssets.leaveGame,
              fit: BoxFit.cover,
              borderRadius: BorderRadius.zero,
            ),
            dialogWidth: dialogWidth,
            primaryButtonText: 'Leave',
            onPrimaryPressed: () => Navigator.of(dialogContext).pop(true),
            onClose: () => Navigator.of(dialogContext).pop(false),
          ),
        );
      },
    );

    if (confirmed == true && mounted) {
      _exitLobby();
    }
  }

  void _exitLobby() {
    if (widget.live != null) {
      widget.live!.onLeave();
      return;
    }
    if (context.canPop()) {
      context.pop();
    }
  }

  /// Pop the current sheet, then run [next] on the next frame so a follow-up
  /// dialog is not fighting the sheet route.
  void _closeOverlayThen(VoidCallback next) {
    Navigator.of(context, rootNavigator: true).pop();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) next();
    });
  }

  Future<void> _showChangeNameDialog() async {
    final String? updated = await showDialog<String>(
      context: context,
      useRootNavigator: true,
      barrierDismissible: true,
      barrierColor: const Color.fromRGBO(31, 31, 31, 0.25),
      builder: (BuildContext dialogContext) {
        return PartyChangeNameDialog(
          initialName: _selfUsername,
          dialogContext: dialogContext,
        );
      },
    );

    if (updated != null && mounted) {
      _applyInGameName(updated);
    }
  }

  void _applyInGameName(String name) {
    final String previous = _selfUsername;
    final bool wasHost = _isHost;
    setState(() {
      final int index = _roster.indexOf(previous);
      if (index >= 0) {
        _roster[index] = name;
      }
      _inGameNameOverride = name;
      if (wasHost) _hostNameOverride = name;
    });
  }

  //*************************** Player Profile ********************************//
  /// Opens the seated player's sheet. Your own seat is Change Name only;
  /// another player's sheet is Promote + Kick for the host.
  void _openPlayerSheet(String username) {
    if (username == _selfUsername) {
      _openSelfSheet();
      return;
    }

    showSDeckProfileBottomSheet(
      context: context,
      title: username,
      background: const SDeckVisualPlaceholder(
        asset: SDeckPartyAssets.viewProfileVibrantYellow,
        borderRadius: BorderRadius.zero,
      ),
      // In-game name + mutual friends. Username stays off the card for anonymity.
      avatarIndicatorType: SDeckAvatarIndicatorType.textOnly,
      avatarIndicatorText: 'Knows 3+',
      avatarIndicatorAvatar: SDeckVisualPlaceholder(
        borderRadius: BorderRadius.circular(SDeckRadius.borderRadius4),
      ),
      navLink: true,
      navLinkTitle: 'View',
      // TODO(party): push this player's profile.
      onNavLinkTap: () {},
      buttons: _isHost ? _hostPlayerActions(username) : null,
    );
  }

  /// Figma self profile: in-game name + account username, no View, card is
  /// inert. Change Name is the only action.
  void _openSelfSheet() {
    showSDeckProfileBottomSheet(
      context: context,
      title: _selfUsername,
      background: const SDeckVisualPlaceholder(
        asset: SDeckPartyAssets.viewProfileVibrantYellow,
        borderRadius: BorderRadius.zero,
      ),
      avatarIndicatorType: SDeckAvatarIndicatorType.textOnly,
      avatarIndicatorText: _selfAccountUsername,
      navLink: false,
      buttons: <Widget>[
        SDeckSolidButton(
          text: 'Change Name',
          size: SDeckButtonSize.large,
          fullWidth: true,
          iconLocation: SDeckButtonIconLocation.left,
          iconTextGap: SDeckSpace.gap6,
          icon: SDeckIcons(
            SDeckIcon.edit,
            size: SDeckSize.size24,
            color: context.component.solidButtonIcon,
          ),
          onPressed: () => _closeOverlayThen(_showChangeNameDialog),
        ),
      ],
    );
  }

  List<Widget> _hostPlayerActions(String username) {
    final bool canHost = _canPromoteToHost(username);
    return <Widget>[
      SDeckSolidButton(
        text: 'Promote to Host',
        size: SDeckButtonSize.large,
        fullWidth: true,
        enabled: canHost,
        iconLocation: SDeckButtonIconLocation.left,
        iconTextGap: SDeckSpace.gap6,
        icon: SDeckIcons(
          SDeckIcon.crown,
          size: SDeckSize.size24,
          color: context.component.solidButtonIcon,
        ),
        onPressed: canHost ? () => _promoteToHost(username) : () {},
      ),
      SDeckOutlineButton(
        text: 'Kick',
        size: SDeckButtonSize.large,
        fullWidth: true,
        color: SDeckOutlineButtonColor.brightCoral,
        iconLocation: SDeckButtonIconLocation.left,
        iconTextGap: SDeckSpace.gap6,
        icon: SDeckIcons(
          SDeckIcon.x,
          size: SDeckSize.size24,
          color: context.semantic.error,
        ),
        onPressed: () => _showKickDialog(username),
      ),
    ];
  }

  /// Account username shown in kick / promote copy. Distinct from the in-game
  /// name on the player card so the party can stay anonymous in the lobby grid.
  // TODO(backend): resolve the seated player's Social username from the party.
  String _accountUsername(String inGameName) {
    switch (inGameName) {
      case 'thabang':
        return 'tpsoftdev';
      case 'ethan':
        return 'eth6n';
      default:
        return inGameName;
    }
  }

  /// True when this seated player owns a game and can take host.
  // TODO(backend): replace with the live ownership check from the party.
  bool _canPromoteToHost(String inGameName) => inGameName == 'thabang';

  bool _canManagePlayer(String name) =>
      _isHost && name != _selfUsername && _roster.contains(name);

  /// Update the preview role as well as the toast. Identity stays the same.
  void _promoteToHost(String inGameName) {
    if (!_canManagePlayer(inGameName) || !_canPromoteToHost(inGameName)) return;
    setState(() {
      _hostNameOverride = inGameName;
      _roleOverride = PartyLobbyRole.player;
    });
    Navigator.of(context, rootNavigator: true).pop();
    _enqueueToast(
      status: SDeckToastStatus.info,
      title: 'New Host',
      description: '${_accountUsername(inGameName)} will now lead the party.',
    );
  }

  /// Figma Kick Player Edge Case: confirm before removing someone, then
  /// return to the lobby with a note toast. Back leaves the profile sheet up.
  Future<void> _showKickDialog(String inGameName) async {
    if (!_canManagePlayer(inGameName)) return;
    final String username = _accountUsername(inGameName);
    final double dialogWidth =
        MediaQuery.sizeOf(context).width - 2 * SDeckSpace.margin32;

    final bool? confirmed = await showDialog<bool>(
      context: context,
      useRootNavigator: true,
      barrierDismissible: true,
      barrierColor: const Color.fromRGBO(31, 31, 31, 0.25),
      builder: (BuildContext dialogContext) {
        return Dialog(
          backgroundColor: Colors.transparent,
          insetPadding: const EdgeInsets.all(SDeckSpace.margin32),
          child: SDeckDialog(
            title: 'Wait!',
            description: 'Are you sure you want to kick $username?',
            content: const SDeckVisualPlaceholder(
              asset: SDeckPartyAssets.kickPlayer,
              fit: BoxFit.cover,
              borderRadius: BorderRadius.zero,
            ),
            showClose: false,
            dialogWidth: dialogWidth,
            secondaryButtonText: 'Back',
            onSecondaryPressed: () => Navigator.of(dialogContext).pop(false),
            primaryAction: SDeckSolidButton(
              text: 'Kick',
              size: SDeckButtonSize.medium,
              fullWidth: true,
              color: SDeckSolidButtonColor.brightCoral,
              onPressed: () => Navigator.of(dialogContext).pop(true),
            ),
          ),
        );
      },
    );

    if (confirmed == true && mounted) {
      _kickPlayer(inGameName, username);
    }
  }

  void _kickPlayer(String inGameName, String username) {
    // The role may have changed while the confirmation was open.
    if (!_canManagePlayer(inGameName)) return;
    Navigator.of(context, rootNavigator: true).pop();
    setState(() {
      _roster.remove(inGameName);
    });
    _enqueueToast(
      status: SDeckToastStatus.note,
      title: 'Player Kicked',
      description: '$username is no longer in the party.',
    );
  }

  //*************************** Toast ****************************************//
  void _enqueueToast({
    required SDeckToastStatus status,
    required String title,
    required String description,
  }) {
    final ({SDeckToastStatus status, String title, String description})
    payload = (status: status, title: title, description: description);
    if (_toast == null && !_toastAnim.isAnimating) {
      _displayToast(payload);
    } else {
      _toastQueue.add(payload);
    }
  }

  void _displayToast(
    ({SDeckToastStatus status, String title, String description}) payload,
  ) {
    _toastDismissTimer?.cancel();
    _toastAwaitingRemoval = false;
    setState(() => _toast = payload);
    _toastAnim.duration = _toastEnterDuration;
    _toastAnim.forward(from: 0);
    _toastDismissTimer = Timer(SDeckMotionDuration.wait, () {
      if (mounted) _dismissToast();
    });
  }

  void _dismissToast() {
    _toastDismissTimer?.cancel();
    _toastDismissTimer = null;
    if (_toast == null) return;
    _toastAwaitingRemoval = true;
    _toastAnim.duration = _toastExitDuration;
    _toastAnim.reverse();
  }

  void _onToastAnimationStatus(AnimationStatus status) {
    if (status == AnimationStatus.dismissed && _toastAwaitingRemoval) {
      _toastAwaitingRemoval = false;
      if (!mounted) return;
      setState(() => _toast = null);
      if (_toastQueue.isNotEmpty) {
        _displayToast(_toastQueue.removeAt(0));
      }
    }
  }

  //*************************** Build ****************************************//
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      extendBody: true,
      backgroundColor: context.semantic.surface,
      bottomNavigationBar: widget.live != null ? null : SDeckBottomNavBar(
        currentIndex: 0,
        // Sandbox only — tab switching stays disabled while this lives in Party Dev.
        onTap: (int _) {},
        items: SDeckBottomNavBar.defaultItems,
      ),
      // The toast overlays the top bar, so it sits above the page content.
      body: Stack(
        children: [
          _buildLobby(context),
          if (_toast != null) _buildToastLayer(context),
        ],
      ),
    );
  }

  //*************************** Lobby ****************************************//
  Widget _buildLobby(BuildContext context) {
    // IA: Host options appear only after a saved game is selected.
    // Before selection (and for players), the right action remains Leave.
    final showOptions = _isHost && _lobbyState == PartyLobbyState.gameSelected;
    return SafeArea(
      bottom: false,
      child: Column(
        children: [
          //------------------- Top Bar ------------------//
          SDeckTopNavigationBar(
            left: SDeckTopBarLeft.back,
            type: SDeckTopBarType.page,
            right: SDeckTopBarRight.icon,

            // Figma:
            //
            // Host/selecting:
            //      [ Select Game ]
            //
            // Player/waiting:
            //      Prompt'd sticker
            centerWidget:
                widget.live == null
                    ? _buildLobbyTopBarCenter()
                    : GestureDetector(
                      key: const ValueKey('party-settings'),
                      onTap: widget.live!.onSettings,
                      child: _buildLobbyTopBarCenter(),
                    ),

            // Host manages the party.
            // Player can only leave.
            rightIcon: SDeckIcons(
              key: const ValueKey('party-options'),
              showOptions ? SDeckIcon.more : SDeckIcon.leave,
              size: SDeckSize.size36,
              color:
                  showOptions
                      ? context.component.navigationIcon
                      : context.semantic.error,
            ),
            onLeftPressed: widget.live?.onBack,
            onRightPressed:
                widget.live != null
                    ? (widget.live!.busy
                        ? null
                        : showOptions
                        ? () => widget.live!.onOptions(_leaveParty)
                        : _leaveParty)
                    : (showOptions ? _openYourOptions : _leaveParty),
          ),

          if (widget.live?.busy == true) const LinearProgressIndicator(),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(
                SDeckSpace.margin16,
                SDeckSpace.paddingZero,
                SDeckSpace.margin16,
                SDeckSpace.padding16,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  //---------------- Game State ----------------//
                  _buildLobbyGameState(context),

                  //------------------- Players ------------------//
                  SDeckSectionHeader(
                    title: 'Players',
                    supportingText: '${_roster.length}/$_maxPlayers',
                    padded: false,
                  ),
                  const SizedBox(height: SDeckSpace.gap12),

                  _buildPlayerGrid(context),

                  const SizedBox(height: SDeckSpace.gap16),

                  //------------------- Cards --------------------//
                  const SDeckSectionHeader(title: 'Cards', padded: false),
                  const SizedBox(height: SDeckSpace.gap12),

                  // IA: Only the Party binding can enable a saved summary preview.
                  if (widget.live != null) ...[
                    SDeckOutlineButton(
                      key: const ValueKey('party-topics-examples'),
                      text: 'Topics & Example Prompts',
                      fullWidth: true,
                      enabled: widget.live!.onTopicsExamples != null,
                      onPressed: widget.live!.onTopicsExamples,
                    ),
                    if (widget.live!.topicsStatus != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: Text(
                          widget.live!.topicsStatus!,
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ),
                    if (widget.live!.onRetryTopics != null) ...[
                      const SizedBox(height: SDeckSpace.gap8),
                      SDeckOutlineButton(
                        text: 'Retry setup',
                        size: SDeckButtonSize.small,
                        fullWidth: true,
                        onPressed: widget.live!.onRetryTopics,
                      ),
                    ],
                    const SizedBox(height: SDeckSpace.gap8),
                  ],
                  ConstrainedBox(
                    constraints: const BoxConstraints(
                      minHeight: _cardsTargetHeight,
                    ),
                    child: SDeckImageTarget(
                    title: widget.live?.cardsTitle ?? 'Pick 7 Cards',
                    description: widget.live?.cardsDescription ?? 'Choose from one or many decks.',
                    background: SDeckVisualPlaceholder(
                      asset:
                          widget.live?.cardsAsset ??
                          SDeckPartyAssets.pickSevenCards,
                      borderRadius: BorderRadius.zero,
                    ),
                    // Preserve the team's size at normal text scale; allow content
                    // to grow only when accessibility text needs more room.
                    height: null,
                    centerContent: true,

                    onTap: widget.live?.onCards,
                    ),
                  ),

                  const SizedBox(height: SDeckSpace.gap16),

                  if (widget.live?.cardsStatus != null) widget.live!.cardsStatus!,
                  //------------------- Ready --------------------//
                  SDeckSolidButton(
                    text: widget.live?.ready == true ? 'Unready' : 'Ready',
                    size: SDeckButtonSize.large,
                    fullWidth: true,

                    // Figma keeps Ready disabled while the host is
                    // selecting or creating the game.
                    enabled: widget.live?.onReady != null,
                    onPressed: widget.live?.onReady,
                  ),
                  if (widget.live?.showStart == true &&
                      widget.live != null &&
                      _isHost &&
                      !widget.live!.playing) ...[
                    const SizedBox(height: SDeckSpace.gap16),
                    SDeckSolidButton(text: 'Start Game', fullWidth: true,
                      enabled: widget.live!.onStart != null,
                      onPressed: widget.live!.onStart,
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  //*************************** Lobby Top Bar *********************************//

  /// Builds the center content of the party top bar.
  ///
  /// Figma behavior:
  ///
  /// Host / no game selected:
  ///   dashed "Select Game" control
  ///
  /// Player / host creating:
  ///   selected game sticker
  ///
  /// Game selected:
  ///   selected game sticker
  Widget _buildLobbyTopBarCenter() {
    switch (_lobbyState) {
      case PartyLobbyState.selectingGame:
        return _buildSelectGameButton();

      case PartyLobbyState.creatingGame:
      case PartyLobbyState.gameSelected:
        return Image.asset(
          SDeckIcon.promptdSticker,
          height: _stickerHeight,
          fit: BoxFit.contain,
        );
    }
  }

  Widget _buildSelectGameButton() {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,

      onTap: widget.live?.onSettings,

      child: SDeckDashedBorder(
        color: context.semantic.tertiary,
        strokeWidth: SDeckSize.size2,
        dashLength: 6,
        gapLength: 4,
        borderRadius: SDeckRadius.borderRadius999,
        padding: const EdgeInsets.symmetric(
          horizontal: SDeckSpace.padding12,
          vertical: SDeckSpace.padding8,
        ),
        child: Text(
          'Select Game',
          style: Theme.of(
            context,
          ).textTheme.footer.copyWith(color: context.semantic.secondary),
        ),
      ),
    );
  }

  //*************************** Lobby Game State *******************************//

  /// Content immediately below the navigation bar.
  ///
  /// The new Figma states have three possibilities:
  ///
  /// selectingGame:
  ///   Nothing is displayed beneath the top bar.
  ///
  /// creatingGame:
  ///   Other players see a disabled status banner explaining that the host is
  ///   currently creating the game.
  ///
  /// gameSelected:
  ///   Shows the normal play-style helper already implemented by this page.
  Widget _buildLobbyGameState(BuildContext context) {
    // Normal mode has no custom play-style chips.
    if (!_isCustomAi) return const SizedBox(height: SDeckSpace.gap8);
    switch (_lobbyState) {
      case PartyLobbyState.selectingGame:
        return const SizedBox(height: SDeckSpace.gap8);

      case PartyLobbyState.creatingGame:
        return Column(
          children: [
            const SizedBox(height: SDeckSpace.gap8),

            _buildCreatingGameBanner(context),

            const SizedBox(height: SDeckSpace.gap16),
          ],
        );

      case PartyLobbyState.gameSelected:
        return Column(
          children: [
            _buildLobbyHelper(context),
            const SizedBox(height: SDeckSpace.gap16),
          ],
        );
    }
  }

  Widget _buildCreatingGameBanner(BuildContext context) {
    return Container(
      width: double.infinity,
      height: SDeckSize.size64,
      alignment: Alignment.center,
      padding: const EdgeInsets.symmetric(horizontal: SDeckSpace.padding16),
      decoration: BoxDecoration(
        color: context.semantic.tertiary,
        borderRadius: BorderRadius.circular(SDeckRadius.borderRadius12),
      ),
      child: Text(
        '$_hostInGameName is creating the game...',
        textAlign: TextAlign.center,
        style: Theme.of(
          context,
        ).textTheme.caption.copyWith(color: context.semantic.secondary),
      ),
    );
  }

  //*************************** Toast Layer **********************************//
  /// Sits over the top bar, inset from the safe area like the Figma Safe Area
  /// frame. Tapping the close glyph dismisses it early.
  Widget _buildToastLayer(BuildContext context) {
    return Positioned(
      top: 0,
      left: 0,
      right: 0,
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            SDeckSpace.padding16,
            SDeckSpace.padding16,
            SDeckSpace.padding16,
            SDeckSpace.paddingZero,
          ),
          child: SlideTransition(
            position: _toastSlide,
            child: Align(
              alignment: Alignment.topCenter,
              child: SDeckToast(
                status: _toast!.status,
                title: _toast!.title,
                description: _toast!.description,
                onDismiss: _dismissToast,
              ),
            ),
          ),
        ),
      ),
    );
  }

  //*************************** Lobby Helper *********************************//
  /// Figma lobbyHelper: caption over a centered, wrapping chip list.
  Widget _buildLobbyHelper(BuildContext context) {
    return Center(
      child: SizedBox(
        width: _lobbyHelperWidth,
        child: Column(
          children: [
            Text(
              // The host picked the styles; a player inherits the host's choice.
              _isHost
                  ? 'You chose to play based on:'
                  : 'You will play based on:',
              textAlign: TextAlign.center,
              style: Theme.of(
                context,
              ).textTheme.caption.copyWith(color: context.semantic.secondary),
            ),
            const SizedBox(height: SDeckSpace.gap12),
            Wrap(
              alignment: WrapAlignment.center,
              spacing: SDeckSpace.gap4,
              runSpacing: SDeckSpace.gap4,
              children: <Widget>[
                for (final (String label, SDeckChipColor color) in _playStyles)
                  SDeckChip(label: label, color: color),
              ],
            ),
          ],
        ),
      ),
    );
  }

  //*************************** Player Grid **********************************//
  /// Renders [_maxPlayers] slots: joined players first, then a single invite
  /// target in the next free slot, then empty placeholders for the remainder.
  /// The invite target disappears once the party is full.
  Widget _buildPlayerGrid(BuildContext context) {
    final List<Widget> slots = <Widget>[];
    for (int i = 0; i < _maxPlayers; i++) {
      if (i < _roster.length) {
        final String username = _roster[i];
        slots.add(
          _PlayerSlot(
            username: username,
            uid: widget.live == null ? null : widget.live!.seats[i].id,
            ready: widget.live?.seats[i].ready ?? false,
            onTap: widget.live == null ? () => _openPlayerSheet(username)
                : (widget.live!.busy ? null
                    : () => widget.live!.onPlayer(widget.live!.seats[i].id)),
          ),
        );
      } else if (i == _roster.length) {
        slots.add(
          _InviteSlot(
            key: const ValueKey('party-invite'),
            onTap:
                (widget.live == null || widget.live!.onInvite != null)
                    ? _openInviteSheet
                    : null,
          ),
        );
      } else {
        slots.add(const _EmptySlot());
      }
    }

    final List<Widget> rows = <Widget>[];
    for (int start = 0; start < slots.length; start += _slotsPerRow) {
      if (rows.isNotEmpty) {
        rows.add(const SizedBox(height: SDeckSpace.gap8));
      }
      rows.add(
        _buildSlotRow(
          slots.sublist(start, (start + _slotsPerRow).clamp(0, slots.length)),
        ),
      );
    }
    return Column(children: rows);
  }

  /// Equal-width slots aligned to the top so avatar rows line up even though
  /// only the player slot carries a username beneath it.
  Widget _buildSlotRow(List<Widget> slots) {
    final List<Widget> children = <Widget>[];
    for (int i = 0; i < slots.length; i++) {
      if (i > 0) {
        children.add(const SizedBox(width: SDeckSpace.gap12));
      }
      children.add(Expanded(child: slots[i]));
    }
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: children,
    );
  }
}

//=============================== _PlayerSlot =================================//
/// Figma playerBlockTarget, Player state: waving playerCard + in-game name.
class _PlayerSlot extends StatelessWidget {
  const _PlayerSlot({
    required this.username,
    this.uid,
    this.onTap,
    this.ready = false,
  });

  final bool ready;

  final String username;
  final String? uid;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      type: MaterialType.transparency,
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        splashFactory: NoSplash.splashFactory,
        overlayColor: const WidgetStatePropertyAll<Color?>(Colors.transparent),
        child: Semantics(
          label: ready ? '$username, ready' : username,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Figma profileCardPlaceholder (6535:9773): the waving
              // playerCard fills the square slot. The face is that player's
              // saved profile photo when users/{uid} has one.
              // Figma Ready - All (6071:21617 / 6087:8305): ready state is
              // communicated via Rive PlayerCard brightness once Rive lands.
              AspectRatio(
                aspectRatio: 1,
                child: FittedBox(
                  child: SDeckWaveRightPose(
                    image: uid == null ? null : UserProfileFace(uid: uid),
                  ),
                ),
              ),
              const SizedBox(height: SDeckSpace.gap4),
              Text(
                username,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.footer.copyWith(
                  color: context.component.selectionTargetTitleText,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

//=============================== _InviteSlot =================================//
/// Figma addTarget: square plus target sized to one grid slot.
/// SDeckAddTarget is fixed at 116×156 for deck creation, so it cannot be
/// reused inside this grid.
class _InviteSlot extends StatelessWidget {
  const _InviteSlot({super.key, this.onTap});

  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final BorderRadius radius = BorderRadius.circular(
      SDeckRadius.borderRadius48,
    );
    return AspectRatio(
      aspectRatio: 1,
      child: Material(
        type: MaterialType.transparency,
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: radius,
          splashFactory: NoSplash.splashFactory,
          overlayColor: const WidgetStatePropertyAll<Color?>(
            Colors.transparent,
          ),
          child: Container(
            decoration: BoxDecoration(
              color: context.semantic.tertiary,
              borderRadius: radius,
              border: Border.all(
                color: context.component.selectionTargetBorder,
                width: SDeckSize.size4,
              ),
            ),
            child: Center(
              child: SDeckIcons(
                SDeckIcon.plus,
                size: SDeckSize.size48,
                color: context.component.iconTertiary,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

//=============================== _EmptySlot ==================================//
/// Figma playerBlockTarget, Empty state: a dashed ring for an unclaimed seat.
class _EmptySlot extends StatelessWidget {
  const _EmptySlot();

  @override
  Widget build(BuildContext context) {
    return AspectRatio(
      aspectRatio: 1,
      child: CustomPaint(
        painter: _DashedRingPainter(
          color: context.semantic.tertiary,
          strokeWidth: SDeckSize.size4,
        ),
      ),
    );
  }
}

//============================ _DashedRingPainter =============================//
/// Paints a dashed circle inscribed in the given size. Painted rather than
/// shipped as an asset so the dashes stay evenly spaced at any cell width and
/// the ring picks up the theme color.
class _DashedRingPainter extends CustomPainter {
  const _DashedRingPainter({required this.color, required this.strokeWidth});

  final Color color;
  final double strokeWidth;

  /// Target arc lengths in logical pixels, before rounding to a whole number of
  /// dashes. Tuned against the Figma empty seat.
  static const double _dashLength = 12.0;
  static const double _gapLength = 8.0;

  @override
  void paint(Canvas canvas, Size size) {
    // Inset by half the stroke so the ring is not clipped by the bounds.
    final double radius = (math.min(size.width, size.height) - strokeWidth) / 2;
    if (radius <= 0) return;

    final Rect bounds = Rect.fromCircle(
      center: Offset(size.width / 2, size.height / 2),
      radius: radius,
    );

    // Round to a whole number of dash+gap pairs so the ring closes evenly
    // instead of leaving a short dash where the sweep wraps around.
    const double pairLength = _dashLength + _gapLength;
    final int dashCount = math.max(
      1,
      (2 * math.pi * radius / pairLength).round(),
    );
    final double pairSweep = 2 * math.pi / dashCount;
    final double dashSweep = pairSweep * (_dashLength / pairLength);

    final Paint paint =
        Paint()
          ..color = color
          ..strokeWidth = strokeWidth
          ..style = PaintingStyle.stroke;

    for (int i = 0; i < dashCount; i++) {
      canvas.drawArc(bounds, i * pairSweep, dashSweep, false, paint);
    }
  }

  @override
  bool shouldRepaint(_DashedRingPainter oldDelegate) {
    return oldDelegate.color != color || oldDelegate.strokeWidth != strokeWidth;
  }
}

//============================ PartyChangeNameDialog ==============================//
/// Figma Change Name inputDialog. Prefills the current in-game name; Update
/// stays disabled while the field is empty, then applies immediately.
class PartyChangeNameDialog extends StatefulWidget {
  const PartyChangeNameDialog({
    required this.initialName,
    required this.dialogContext,
    this.enabled = true,
    this.maxLength = 32,
  });

  final String initialName;
  final BuildContext dialogContext;
  final bool enabled;
  final int maxLength;

  @override
  State<PartyChangeNameDialog> createState() => PartyChangeNameDialogState();
}

class PartyChangeNameDialogState extends State<PartyChangeNameDialog> {
  List<TextInputFormatter> get _formatters => <TextInputFormatter>[
    LengthLimitingTextInputFormatter(widget.maxLength),
    FilteringTextInputFormatter.deny(RegExp(r'[\n\r]')),
  ];

  late final TextEditingController _controller = TextEditingController(
    text: widget.initialName,
  );
  late final FocusNode _focus = FocusNode();

  @override
  void initState() {
    super.initState();
    _controller.addListener(_onTextChanged);
  }

  void _onTextChanged() => setState(() {});

  @override
  void dispose() {
    _controller.removeListener(_onTextChanged);
    _controller.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _close() {
    FocusManager.instance.primaryFocus?.unfocus();
    if (Navigator.of(widget.dialogContext).canPop()) {
      Navigator.of(widget.dialogContext).pop();
    }
  }

  void _submit() {
    final String trimmed = _controller.text.trim();
    if (!widget.enabled || trimmed.isEmpty) return;
    FocusManager.instance.primaryFocus?.unfocus();
    if (Navigator.of(widget.dialogContext).canPop()) {
      Navigator.of(widget.dialogContext).pop(trimmed);
    }
  }

  @override
  Widget build(BuildContext context) {
    final bool nameOk = widget.enabled && _controller.text.trim().isNotEmpty;
    final double width =
        MediaQuery.sizeOf(context).width - 2 * SDeckSpace.padding24;

    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.all(SDeckSpace.margin32),
      child: SDeckInputDialog(
        title: 'Change Name',
        showDescription: false,
        showVisualPlaceholder: true,
        content: const SDeckVisualPlaceholder(
          asset: SDeckPartyAssets.changeName,
          borderRadius: BorderRadius.zero,
        ),
        showClose: true,
        showInputSideIcons: false,
        dialogWidth: width,
        onClose: _close,
        inputLabel: 'In-Game Name',
        placeholder: 'Enter a name',
        supportingText: 'This is only visible in this party.',
        primaryButtonText: 'Update',
        primaryButtonEnabled: nameOk,
        onPrimaryPressed: nameOk ? _submit : null,
        inputState: SDeckInputState.hint,
        controller: _controller,
        focusNode: _focus,
        autofocus: true,
        onSubmitted: (_) => _submit(),
        keyboardType: TextInputType.name,
        textInputAction: TextInputAction.done,
        maxLength: widget.maxLength,
        inputFormatters: _formatters,
        enableSuggestions: false,
        autocorrect: false,
      ),
    );
  }
}
