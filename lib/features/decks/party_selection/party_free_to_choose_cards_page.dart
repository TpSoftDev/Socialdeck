/*---------------- party_free_to_choose_cards_page.dart ---------------------*/
// Card grid for one Free-to-Choose source (a deck or Quick Pics). Carries the
// browse-page shelf selection in and out so picks persist across sources.
// Hard cap at 7. Back pops PartyFreeToChooseCardsResult with updated shelf.
//
// Usage:
//   final result = await Navigator.of(context).push<PartyFreeToChooseCardsResult>(
//     MaterialPageRoute(
//       builder: (_) => PartyFreeToChooseCardsPage(
//         title: 'Quick Pics',
//         cards: quickPics.cards,
//         initialSelected: selected,
//         initialResolvedPaths: paths,
//       ),
//     ),
//   );
/*--------------------------------------------------------------------------*/

//-------------------------------- Imports --------------------------------//
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:socialdeck/design_system/index.dart';
import 'package:socialdeck/features/decks/data/local_photo_resolver.dart';
import 'package:socialdeck/features/decks/domain/deck_card_entity.dart';
import 'package:socialdeck/features/decks/domain/deck_entity.dart';
import 'package:socialdeck/features/decks/domain/decks_repository.dart';
import 'package:socialdeck/features/decks/party_selection/party_hand_selection.dart';
import 'package:socialdeck/features/decks/providers/decks_actions_provider.dart';
import 'package:socialdeck/features/decks/providers/decks_providers.dart';
import 'package:socialdeck/features/decks/shared/move/sdeck_move_grid.dart';

//---------------------- PartyFreeToChooseCardsResult -----------------------//
class PartyFreeToChooseCardsResult {
  const PartyFreeToChooseCardsResult({
    required this.selected,
    required this.resolvedPaths,
  });

  final List<DeckCardEntity> selected;
  final Map<String, String> resolvedPaths;
}

//---------------------- PartyFreeToChooseCardsPage -------------------------//
class PartyFreeToChooseCardsPage extends StatefulWidget {
  const PartyFreeToChooseCardsPage({
    super.key,
    required this.title,
    required this.cards,
    required this.initialSelected,
    required this.initialResolvedPaths,
    this.quickPics = false,
  });

  final String title;
  final List<DeckCardEntity> cards;
  final List<DeckCardEntity> initialSelected;
  final Map<String, String> initialResolvedPaths;

  /// Party Quick Pics uses the deck-review playing-card grid and the
  /// Select Quick Pics chrome. A made deck keeps the square photo grid.
  final bool quickPics;

  @override
  State<PartyFreeToChooseCardsPage> createState() =>
      _PartyFreeToChooseCardsPageState();
}

class _PartyFreeToChooseCardsPageState
    extends State<PartyFreeToChooseCardsPage> {
  //*************************** Layout **************************************//
  static const int _columns = 4;

  //*************************** Selection ***********************************//
  late final List<DeckCardEntity> _selected;
  late List<DeckCardEntity> _order;
  late final Map<String, String> _resolvedPaths;
  final _resolver = const LocalPhotoResolver();

  @override
  void initState() {
    super.initState();
    _selected = List<DeckCardEntity>.from(widget.initialSelected);
    _order = List<DeckCardEntity>.from(widget.cards);
    _resolvedPaths = Map<String, String>.from(widget.initialResolvedPaths);
  }

  PartyFreeToChooseCardsResult get _result => PartyFreeToChooseCardsResult(
        selected: List<DeckCardEntity>.unmodifiable(_selected),
        resolvedPaths: Map<String, String>.unmodifiable(_resolvedPaths),
      );

  //*************************** Build ***************************************//
  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        context.pop(_result);
      },
      child: Scaffold(
        backgroundColor: context.semantic.surface,
        body: SafeArea(
          child: Column(
            children: [
              SDeckTopNavigationBar(
                left: SDeckTopBarLeft.back,
                type: SDeckTopBarType.subpage,
                right: widget.quickPics
                    ? SDeckTopBarRight.button
                    : SDeckTopBarRight.none,
                title: widget.title,
                rightButtonLabel: 'Cancel',
                rightButtonSize: SDeckButtonSize.small,
                onRightPressed: widget.quickPics ? () => context.pop() : null,
                onLeftPressed: () => context.pop(_result),
              ),
              Expanded(child: _buildBody(context)),
              _buildShelf(),
              if (widget.quickPics) _buildQuickPicsActions(context),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildShelf() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        SDeckSpace.margin16,
        SDeckSpace.gap12,
        SDeckSpace.margin16,
        SDeckSpace.margin16,
      ),
      child: SDeckCardList(
        items: [
          for (final card in _selected)
            SDeckCardListItem(
              imagePath: _resolvedPaths[card.id] ?? card.localPath,
              onRemove: () => _toggleCard(card),
            ),
        ],
      ),
    );
  }

  Widget _buildQuickPicsActions(BuildContext context) {
    final hasSelection = _selected.isNotEmpty;
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        SDeckSpace.margin16,
        0,
        SDeckSpace.margin16,
        SDeckSpace.margin16,
      ),
      child: Row(
        children: [
          SDeckOutlineButton(
            icon: SDeckIcons(
              SDeckIcon.trash,
              size: SDeckSize.size24,
              color: context.semantic.error,
            ),
            iconLocation: SDeckButtonIconLocation.only,
            size: SDeckButtonSize.large,
            color: SDeckOutlineButtonColor.brightCoral,
            enabled: hasSelection,
            onPressed: hasSelection ? _deleteSelected : null,
          ),
          const SizedBox(width: SDeckSpace.gap8),
          Expanded(
            child: SDeckSolidButton(
              text: 'Copy to Deck',
              size: SDeckButtonSize.large,
              fullWidth: true,
              onPressed: hasSelection ? _copySelectedToDeck : null,
            ),
          ),
        ],
      ),
    );
  }

  Widget _playingCard(DeckCardEntity card, {required bool held}) {
    return SDeckPlayingCard(
      size: SDeckPlayingCardSize.small,
      shadow: SDeckPlayingCardShadow.none,
      state: held
          ? SDeckPlayingCardState.moveHeld
          : _isSelected(card)
          ? SDeckPlayingCardState.selected
          : SDeckPlayingCardState.default_,
      imagePath: _resolvedPaths[card.id] ?? card.localPath,
      scale: card.scale,
      panX: card.panX,
      panY: card.panY,
    );
  }

  Widget _buildQuickPicsGrid() {
    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: SDeckSpace.margin16),
      child: SDeckMoveGrid<DeckCardEntity>(
        items: _order,
        leading: const SDeckAddTarget(),
        onReorder: (next) => setState(() => _order = next),
        onItemTap: _toggleCard,
        tiltDegrees: (card) => card.tiltDegrees,
        itemBuilder: (card) => _playingCard(card, held: false),
        heldItemBuilder: (card) => _playingCard(card, held: true),
      ),
    );
  }

  Future<void> _deleteSelected() async {
    final ids = _selected.map((card) => card.id).toSet();
    final ok = await ProviderScope.containerOf(context)
        .read(decksActionsProvider.notifier)
        .removeCardsFromQuickPics(ids);
    if (!mounted || !ok) return;
    setState(() {
      _order.removeWhere((card) => ids.contains(card.id));
      _selected.removeWhere((card) => ids.contains(card.id));
      _resolvedPaths.removeWhere((id, _) => ids.contains(id));
    });
  }

  Future<void> _copySelectedToDeck() async {
    final decks =
        ProviderScope.containerOf(context)
            .read(decksWatchProvider)
            .valueOrNull ??
        const <DeckEntity>[];
    if (!mounted || decks.isEmpty) return;
    await showSDeckBottomSheet(
      context: context,
      title: 'Copy to Deck',
      buttons: [
        for (final deck in decks)
          SDeckSolidButton(
            text: deck.name,
            size: SDeckButtonSize.large,
            fullWidth: true,
            onPressed: () async {
              Navigator.of(context, rootNavigator: true).pop();
              final drafts = <NewDeckCardDraft>[];
              for (final card in _selected) {
                final path = _resolvedPaths[card.id] ?? card.localPath;
                if (path.isEmpty) continue;
                drafts.add(
                  NewDeckCardDraft(localPath: path, assetId: card.assetId),
                );
              }
              if (drafts.isEmpty || !mounted) return;
              await ProviderScope.containerOf(context)
                  .read(decksActionsProvider.notifier)
                  .addCardsToDeck(deckId: deck.id, drafts: drafts);
            },
          ),
      ],
    );
  }

  Widget _buildBody(BuildContext context) {
    if (widget.quickPics) {
      if (_order.isEmpty) {
        return Center(
          child: Text(
            'No photos in this source yet.',
            style: Theme.of(context).textTheme.body,
          ),
        );
      }
      return _buildQuickPicsGrid();
    }
    final cards = _order;
    if (cards.isEmpty) {
      return Center(
        child: Text(
          'No photos in this source yet.',
          style: Theme.of(context).textTheme.body,
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: SDeckSpace.margin16),
      child: GridView.builder(
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: _columns,
          crossAxisSpacing: SDeckSpace.gap4,
          mainAxisSpacing: SDeckSpace.gap4,
        ),
        itemCount: cards.length,
        itemBuilder: (context, index) {
          final card = cards[index];
          return _DeckCardThumbnail(
            imagePath: _resolvedPaths[card.id] ?? card.localPath,
            selected: _isSelected(card),
            corner: _cornerFor(index, cards.length),
            onTap: () => _toggleCard(card),
          );
        },
      ),
    );
  }

  //*************************** Selection ***********************************//
  bool _isSelected(DeckCardEntity card) {
    return _selected.any((picked) => picked.id == card.id);
  }

  SDeckMediaTargetCorner _cornerFor(int index, int count) {
    final isTop = index < _columns;
    final isBottom = index >= ((count - 1) ~/ _columns) * _columns;
    final column = index % _columns;
    final isLeft = column == 0;
    final isRight = column == _columns - 1;
    final lastRowIsFull = count % _columns == 0;

    if (isTop && isLeft) return SDeckMediaTargetCorner.topLeft;
    if (isTop && isRight) return SDeckMediaTargetCorner.topRight;
    if (isBottom && isLeft) return SDeckMediaTargetCorner.bottomLeft;
    if (isBottom && isRight && lastRowIsFull) {
      return SDeckMediaTargetCorner.bottomRight;
    }
    return SDeckMediaTargetCorner.none;
  }

  Future<void> _toggleCard(DeckCardEntity card) async {
    if (_isSelected(card)) {
      setState(() {
        _selected.removeWhere((picked) => picked.id == card.id);
        _resolvedPaths.remove(card.id);
      });
      return;
    }

    if (_selected.length >= PartyHandSelection.handSize) return;

    setState(() => _selected.add(card));

    final path = await _resolver.resolveCardPath(card);
    if (!mounted || !_isSelected(card)) return;
    if (path == null) {
      setState(() {
        _selected.removeWhere((picked) => picked.id == card.id);
      });
      return;
    }

    setState(() => _resolvedPaths[card.id] = path);
  }
}

//--------------------------- Deck Card Thumbnail ---------------------------//
class _DeckCardThumbnail extends StatelessWidget {
  final String imagePath;
  final bool selected;
  final SDeckMediaTargetCorner corner;
  final VoidCallback onTap;

  const _DeckCardThumbnail({
    required this.imagePath,
    required this.selected,
    required this.corner,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final file = File(imagePath);
    final hasFile = imagePath.isNotEmpty && file.existsSync();

    return SDeckMediaTarget(
      image: hasFile ? FileImage(file) : null,
      selected: selected,
      corner: corner,
      onTap: onTap,
    );
  }
}
