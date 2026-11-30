/*-------------------- prompt_setup_host_page.dart -----------------------*/
// IA: Shared Game Library used by the normal Party lobby and Dev Tools.
// Live callbacks keep navigation and permission checks with the Party caller.
/*--------------------------------------------------------------------------*/

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:socialdeck/config/routes/constants/route_constants.dart';
import 'package:socialdeck/design_system/index.dart';
import '../../providers/game_setup_provider.dart';

//------------------------------- PromptSetupHostPage -----------------------------//

class PromptSetupHostPage extends ConsumerStatefulWidget {
  const PromptSetupHostPage({
    super.key,
    this.onNormal,
    this.onCustom,
    this.onBack,
    this.live = false,
  });
  final VoidCallback? onNormal, onCustom, onBack;
  final bool live;

  @override
  ConsumerState<PromptSetupHostPage> createState() => _PromptSetupHostState();
}

//
class _PromptSetupHostState extends ConsumerState<PromptSetupHostPage> {
  //Backend Communication Funcitons

  void _setGame(String toPlay) {
    ref.read(gameSetupProvider.notifier).updateGame(toPlay);
  }

  void _setAIUse(bool use) {
    ref.read(gameSetupProvider.notifier).updateAIUse(use);
  }

  //Frontend code

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.semantic.surface,
      body: SafeArea(
        child: Column(
          children: [
            //------------------------ Top Navigation ------------------------//
            SDeckTopNavigationBar(
              onLeftPressed: widget.onBack,
              left: SDeckTopBarLeft.back,
              type: SDeckTopBarType.subpage,
              right: SDeckTopBarRight.none,
              title: 'Game Library',
            ),

            //------------------------ Main Content Area ---------------------//
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(
                  horizontal: SDeckSpace.margin16,
                ),
                child: Column(
                  spacing: SDeckSpace.gap12,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const SDeckSectionHeader(title: 'Open Beta', padded: false),
                    _PromptGameTarget(
                      onTap: () {
                        if (!widget.live) _setGame("Prompt'd");
                        _showPlayPromptdSheet(context);
                      },
                    ),
                    const _ComingSoonCta(),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showPlayPromptdSheet(BuildContext context) {
    showSDeckBottomSheet(
      context: context,
      title: "Play Prompt'd",
      buttons: [
        _PromptPlayOption(
          title: 'Normal',
          description: 'Quick and easy setup.',
          asset: SDeckPartyAssets.normalFunny,
          onTap: () {
            if (!widget.live) _setAIUse(false);
            Navigator.of(context, rootNavigator: true).pop();
            if (widget.onNormal != null) { widget.onNormal!(); }
            else { context.push(AppPaths.defaultPartyDev); }
          },
        ),
        _PromptPlayOption(
          title: 'Custom AI',
          description: 'Generate custom prompts based on inputs.',
          asset: SDeckPartyAssets.customAi,
          // IA: The normal Party caller supplies a guarded route to setup.
          onTap:
              widget.live
                  ? (widget.onCustom == null
                      ? null
                      : () {
                        Navigator.of(context, rootNavigator: true).pop();
                        widget.onCustom!();
                      })
                  : () {
                    _setAIUse(true);
                    Navigator.of(context, rootNavigator: true).pop();
                    context.push(AppPaths.promptCustomSetupDev);
                  },
        ),
        SDeckOutlineButton(
          text: 'How to Play',
          size: SDeckButtonSize.large,
          fullWidth: true,
          iconLocation: SDeckButtonIconLocation.left,
          iconTextGap: SDeckSpace.gap6,
          icon: SDeckIcons(
            SDeckIcon.information,
            size: SDeckSize.size24,
            color: context.component.outlineButtonText,
          ),
          onPressed: () {
            Navigator.of(context, rootNavigator: true).pop();
            context.push(AppPaths.store);
          },
        ),
      ],
    );
  }
}

//------------------------------- _PromptPlayOption -----------------------------//
class _PromptPlayOption extends StatelessWidget {
  const _PromptPlayOption({
    required this.title,
    required this.description,
    required this.asset,
    this.onTap,
  });

  final String title;
  final String description;
  final SDeckThemedAsset asset;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return SDeckImageTarget(
      title: title,
      description: description,
      background: SDeckVisualPlaceholder(
        asset: asset,
        fit: BoxFit.cover,
        alignment: Alignment.centerRight,
        borderRadius: BorderRadius.zero,
      ),
      onTap: onTap,
    );
  }
}

//------------------------------- _ComingSoonCta -----------------------------//
class _ComingSoonCta extends StatelessWidget {
  const _ComingSoonCta();

  @override
  Widget build(BuildContext context) {
    return Column(
      spacing: SDeckSpace.gap12,
      children: [
        AspectRatio(
          aspectRatio: 370 / 185,
          child: SDeckVisualPlaceholder(
            asset: SDeckPartyAssets.gamesComingSoon,
            borderRadius: BorderRadius.circular(SDeckRadius.borderRadius16),
          ),
        ),
        Text(
          'More games coming soon!',
          style: Theme.of(context).textTheme.bodyLarge!.copyWith(
            color: context.component.textSecondary,
          ),
        ),
      ],
    );
  }
}

//------------------------------- _PromptGameTarget -----------------------------//
class _PromptGameTarget extends StatelessWidget {
  const _PromptGameTarget({this.onTap});

  static const double _maxWidth = 435.0;

  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final BorderRadius outerRadius = BorderRadius.circular(
      SDeckRadius.borderRadius16,
    );
    final Color infoColor = context.semantic.secondaryVariant;

    final Widget card = Material(
      type: MaterialType.transparency,
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: outerRadius,
        splashFactory: NoSplash.splashFactory,
        overlayColor: const WidgetStatePropertyAll<Color?>(Colors.transparent),
        child: Container(
          width: double.infinity,
          decoration: BoxDecoration(
            color: context.semantic.surface,
            borderRadius: outerRadius,
            border: Border.all(
              color: context.component.selectionTargetBorder,
              width: SDeckSize.size4,
            ),
          ),
          child: ClipRRect(
            borderRadius: outerRadius,
            child: Stack(
              children: [
                const Positioned.fill(
                  child: IgnorePointer(
                    child: SDeckVisualPlaceholder(
                      asset: SDeckPartyAssets.promptdPreview,
                      fit: BoxFit.cover,
                      alignment: Alignment.centerRight,
                      borderRadius: BorderRadius.zero,
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.all(SDeckSpace.padding12),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Image.asset(
                          SDeckIcon.promptdSticker,
                          width: 133.953,
                          height: SDeckSize.size48,
                          fit: BoxFit.contain,
                        ),
                        const SizedBox(height: SDeckSpace.gap4),
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _GameInfoStat(
                              iconPath: SDeckIcon.player,
                              label: '2-8',
                              color: infoColor,
                            ),
                            const SizedBox(width: SDeckSpace.gap8),
                            _GameInfoStat(
                              iconPath: SDeckIcon.clock,
                              label: '10-15 mins',
                              color: infoColor,
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );

    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        if (constraints.maxWidth <= _maxWidth) return card;
        return Align(
          alignment: Alignment.center,
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: _maxWidth,
              minHeight: constraints.minHeight,
              maxHeight: constraints.maxHeight,
            ),
            child: card,
          ),
        );
      },
    );
  }
}

//------------------------------- _GameInfoStat -----------------------------//
class _GameInfoStat extends StatelessWidget {
  const _GameInfoStat({
    required this.iconPath,
    required this.label,
    required this.color,
  });

  final String iconPath;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: SDeckSize.size16,
          height: SDeckSize.size16,
          child: SDeckIcons(iconPath, size: SDeckSize.size16, color: color),
        ),
        const SizedBox(width: SDeckSpace.gap4),
        Text(
          label,
          style: Theme.of(context).textTheme.footer.copyWith(color: color),
        ),
      ],
    );
  }
}
