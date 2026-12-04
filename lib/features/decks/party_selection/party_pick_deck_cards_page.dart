/*------------------- party_pick_deck_cards_page.dart -----------------------*/
// Handpick exactly 7 cards from one DeckEntity after Party Pick a Deck.
// Uses the same tilted small playing cards as the deck review grid.
// Save resolves on-device paths and pops List<NewDeckCardDraft>.
/*--------------------------------------------------------------------------*/

//-------------------------------- Imports --------------------------------//
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:socialdeck/design_system/index.dart';
import 'package:socialdeck/features/decks/data/local_photo_resolver.dart';
import 'package:socialdeck/features/decks/domain/deck_card_entity.dart';
import 'package:socialdeck/features/decks/domain/deck_entity.dart';
import 'package:socialdeck/features/decks/domain/decks_repository.dart';
import 'package:socialdeck/features/decks/party_selection/party_hand_selection.dart';

//------------------------- PartyPickDeckCardsPage --------------------------//
class PartyPickDeckCardsPage extends StatefulWidget {
  const PartyPickDeckCardsPage({super.key, required this.deck});

  final DeckEntity deck;

  @override
  State<PartyPickDeckCardsPage> createState() => _PartyPickDeckCardsPageState();
}

class _PartyPickDeckCardsPageState extends State<PartyPickDeckCardsPage> {
  //*************************** Layout **************************************//
  static const int _handSize = 7;

  //*************************** Selection ***********************************//
  // Order in this list is the order shown in the shelf and uploaded.
  final List<DeckCardEntity> _selected = [];
  final Map<String, String> _resolvedPaths = {};
  final _resolver = const LocalPhotoResolver();

  bool get _canSave => _selected.length == _handSize;

  @override
  void initState() {
    super.initState();
    for (final card in widget.deck.cards) {
      _resolve(card);
    }
  }

  Future<void> _resolve(DeckCardEntity card) async {
    final path = await _resolver.resolveCardPath(card);
    if (!mounted || path == null) return;
    setState(() => _resolvedPaths[card.id] = path);
  }

  //*************************** Build ***************************************//
  @override
  Widget build(BuildContext context) {
    final cards = widget.deck.cards;

    return Scaffold(
      backgroundColor: context.semantic.surface,
      body: SafeArea(
        child: Column(
          children: [
            _buildTopBar(),
            Expanded(child: _buildBody(context, cards)),
            _buildShelf(),
            _buildUseButton(),
          ],
        ),
      ),
    );
  }

  Widget _buildTopBar() {
    return SDeckTopNavigationBar(
      left: SDeckTopBarLeft.back,
      type: SDeckTopBarType.subpage,
      right: SDeckTopBarRight.none,
      title: widget.deck.name,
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
        countLabel: '${_selected.length}/$_handSize Selected',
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

  Widget _buildUseButton() {
    final canUse = PartyHandSelection.canConfirm(_selected.length);
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        SDeckSpace.margin16,
        0,
        SDeckSpace.margin16,
        SDeckSpace.margin16,
      ),
      child: SDeckSolidButton(
        text: PartyHandSelection.ctaLabel(_selected.length),
        size: SDeckButtonSize.large,
        fullWidth: true,
        onPressed: canUse ? _onSavePressed : null,
      ),
    );
  }

  Widget _buildBody(BuildContext context, List<DeckCardEntity> cards) {
    if (cards.isEmpty) {
      return Center(
        child: Text(
          'This deck has no photos yet.',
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
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SDeckSectionHeader(
                  title: 'All Cards',
                  supportingText: '${cards.length}/${DeckEntity.maxCards}',
                  padded: false,
                ),
                const SizedBox(height: SDeckSpace.gap12),
                Wrap(
                  spacing: gap,
                  runSpacing: gap,
                  children: [
                    for (final card in cards)
                      SizedBox(
                        width: cellWidth,
                        height: cellHeight,
                        child: Transform.rotate(
                          angle: card.tiltDegrees * math.pi / 180,
                          child: GestureDetector(
                            onTap: () => _toggleCard(card),
                            child: FittedBox(
                              fit: BoxFit.fill,
                              child: SDeckPlayingCard(
                                size: SDeckPlayingCardSize.small,
                                shadow: SDeckPlayingCardShadow.none,
                                state:
                                    _isSelected(card)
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

    if (_selected.length >= _handSize) return;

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

  Future<void> _onSavePressed() async {
    final drafts = <NewDeckCardDraft>[];
    for (final card in _selected) {
      var path = _resolvedPaths[card.id];
      path ??= await _resolver.resolveCardPath(card);
      if (path == null) {
        if (!mounted) return;
        return;
      }
      drafts.add(NewDeckCardDraft(localPath: path, assetId: card.assetId));
    }
    if (!mounted) return;
    context.pop(drafts);
  }
}
