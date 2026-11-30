import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:socialdeck/config/routes/constants/route_constants.dart';
import 'package:socialdeck/design_system/index.dart';

import 'package:socialdeck/features/home/presentation/dialogs/home_party_flow_dialogs.dart';

//--------------------------- HomeInPartyRouteArgs ---------------------------//
class HomeInPartyRouteArgs {
  const HomeInPartyRouteArgs({
    this.partyTitle = "eth6nhunt's Party",
    this.partySubtitle = "Prompt'd",
  });

  final String partyTitle;
  final String partySubtitle;

  /// Party strip title after **Create Party** → in-game name (e.g. `Alex` →
  /// **Alex's Party**), same subtitle as default until a game is chosen.
  factory HomeInPartyRouteArgs.fromCreatedPartyInGameName(String inGameName) {
    final String n = inGameName.trim();
    return HomeInPartyRouteArgs(
      partyTitle: "$n's Party",
      partySubtitle: "Prompt'd",
    );
  }
}

//----------------------------- HomeInPartyPage --------------------------//
/// Home – In Party
/// Top: **Home** + avatar; then current party card, **What’s New?** carousel,
/// **Create Party** / **Join a Party**. Bottom nav comes from the app shell.
/// The carousel sits in an [Expanded] so its height **fills whatever space is
/// left** after the three cards and gaps (Figma may show a fixed artboard
/// height; in Flutter this tracks the real viewport and keyboard).
class HomeInPartyPage extends StatelessWidget {
  const HomeInPartyPage({
    super.key,
    this.partyTitle = "eth6nhunt's Party",
    this.partySubtitle = "Prompt'd",
  });

  /// Leader party title (e.g. `eth6nhunt's Party`).
  final String partyTitle;

  /// Secondary line (e.g. selected game `Prompt'd`).
  final String partySubtitle;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.semantic.surface,
      body: SafeArea(
        bottom: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            SDeckTopNavigationBar(
              type: SDeckTopBarType.page,
              left: SDeckTopBarLeft.none,
              right: SDeckTopBarRight.profile,
              title: 'Home',
            ),
            Expanded(
              child: Padding(
                // Figma (Home): `Space/Padding/padding16` between last card
                // (Join) and `bottomNavBar`; bar uses `padding24` top / `padding16`
                // bottom internally (node 314:2819).
                padding: const EdgeInsets.fromLTRB(
                  SDeckSpace.padding16,
                  SDeckSpace.gap8,
                  SDeckSpace.padding16,
                  SDeckSpace.padding16,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    const SDeckSelectionTargetCard(
                      title: 'Your Party',
                      description: "Prompt'd",
                      background: SDeckVisualPlaceholder(
                        borderRadius: BorderRadius.zero,
                      ),
                      onTap: null,
                    ),
                    const SizedBox(height: SDeckSpace.gap8),
                    Expanded(
                      child: LayoutBuilder(
                        builder:
                            (BuildContext context, BoxConstraints constraints) {
                          return SDeckCarouselCard(
                            title: "What's New?",
                            description:
                                "Here's an update on what's going on...",
                            totalSegments: 3,
                            currentIndex: 0,
                            height: constraints.maxHeight,
                            background: const SDeckVisualPlaceholder(
                              borderRadius: BorderRadius.zero,
                            ),
                            onPrevious: () {},
                            onNext: () {},
                          );
                        },
                      ),
                    ),
                    const SizedBox(height: SDeckSpace.gap8),
                    SDeckSelectionTargetCard(
                      title: 'Create Party',
                      description: 'Start a new game',
                      backgroundAssetPath:
                          SDeckIcon.checkeredBackground,
                          onTap: () => HomePartyFlowDialogs.showLeavePartyThen(
                            context,
                            onLeaveParty: () =>
                                HomePartyFlowDialogs.showCreatePartyLetsBegin(
                              context,
                              onNamedComplete:
                                  (BuildContext ctx, String inGameName) {
                                ctx.go(
                                  AppPaths.homeInParty,
                                  extra:
                                      HomeInPartyRouteArgs.fromCreatedPartyInGameName(
                                    inGameName,
                                  ),
                                );
                              },
                            ),
                            onDisbandParty: () =>
                                context.go(AppPaths.home),
                          ),
                    ),
                    const SizedBox(height: SDeckSpace.gap8),
                    SDeckSelectionTargetCard(
                      title: 'Join a Party',
                      description: 'Insert a game code',
                      backgroundAssetPath:
                          SDeckIcon.checkeredBackground,
                      onTap: () => HomePartyFlowDialogs.showLeavePartyThen(
                            context,
                            onLeaveParty: () =>
                                HomePartyFlowDialogs.showJoinPartyFlow(
                              context,
                            ),
                            onDisbandParty: () =>
                                context.go(AppPaths.home),
                          ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
