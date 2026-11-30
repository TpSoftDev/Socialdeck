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
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:socialdeck/design_system/index.dart';
import 'package:socialdeck/features/decks/data/local_photo_resolver.dart';
import 'package:socialdeck/features/decks/domain/deck_card_entity.dart';
import 'package:socialdeck/features/decks/domain/quick_pics_entity.dart';
import 'package:socialdeck/features/decks/party_selection/party_hand_selection.dart';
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
    for (final card in widget.cards) {
      _resolve(card);
    }
  }

  Future<void> _resolve(DeckCardEntity card) async {
    if (_resolvedPaths.containsKey(card.id)) return;
    final path = await _resolver.resolveCardPath(card);
    if (!mounted || path == null) return;
    setState(() => _resolvedPaths[card.id] = path);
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
              _buildUseAnyButton(),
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
        emptyLabel: 'No cards selected.',
        countLabel: '${_selected.length}/${PartyHandSelection.handSize} Selected',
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

  Widget _buildUseAnyButton() {
    final count = _selected.length;
    final canUse = PartyHandSelection.canConfirm(count);
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        SDeckSpace.margin16,
        0,
        SDeckSpace.margin16,
        SDeckSpace.margin16,
      ),
      child: SDeckSolidButton(
        text: PartyHandSelection.ctaLabel(count),
        size: SDeckButtonSize.large,
        fullWidth: true,
        onPressed: canUse ? () => context.pop(_result) : null,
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
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SDeckSectionHeader(
            title: 'All Cards',
            supportingText: '${_order.length}/${QuickPicsEntity.maxCards}',
            padded: false,
          ),
          const SizedBox(height: SDeckSpace.gap12),
          SDeckMoveGrid<DeckCardEntity>(
        items: _order,
        leading: const SDeckAddTarget(),
        onReorder: (next) => setState(() => _order = next),
        onItemTap: _toggleCard,
        tiltDegrees: (card) => card.tiltDegrees,
        itemBuilder: (card) => _playingCard(card, held: false),
        heldItemBuilder: (card) => _playingCard(card, held: true),
          ),
        ],
      ),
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
      child: LayoutBuilder(
        builder: (context, constraints) {
          const gap = SDeckSpace.gap12;
          final cellWidth = (constraints.maxWidth - gap * 2) / 3;
          final cellHeight = cellWidth / (116 / 156);
          return SingleChildScrollView(
            child: Wrap(
              spacing: gap,
              runSpacing: gap,
              children: [
                for (final card in cards)
                  SizedBox(
                    width: cellWidth,
                    height: cellHeight,
                    child: Transform.rotate(
                      angle: card.tiltDegrees * 3.141592653589793 / 180,
                      child: GestureDetector(
                        onTap: () => _toggleCard(card),
                        child: FittedBox(
                          fit: BoxFit.fill,
                          child: SDeckPlayingCard(
                            size: SDeckPlayingCardSize.small,
                            shadow: SDeckPlayingCardShadow.none,
                            state: _isSelected(card)
                                ? SDeckPlayingCardState.selected
                                : SDeckPlayingCardState.default_,
                            imagePath:
                                _resolvedPaths[card.id] ?? card.localPath,
                            scale: card.scale,
                            panX: card.panX,
                            panY: card.panY,
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }

  //*************************** Selection ***********************************//
  bool _isSelected(DeckCardEntity card) {
    return _selected.any((picked) => picked.id == card.id);
  }

  Future<void> _toggleCard(DeckCardEntity card) async {
    if (_isSelected(card)) {
      setState(() {
        _selected.removeWhere((picked) => picked.id == card.id);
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
