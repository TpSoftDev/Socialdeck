/*----------------------- promptd_match_fixture.dart ------------------------*/
// PromptdMatchFixture is one match held in memory: two players or three.
// The first slot is this phone. Its hand has seven cards, and pickEndsAt
// is the shared moment the pick closes. The other slots stay empty until a
// later step fills them.
//
// Usage:
//   PromptdMatchFixture.pair()
//   fixture.placeCard(0)
//   fixture.putCardBack()
//   fixture.secondsLeft(DateTime.now())
/*--------------------------------------------------------------------------*/

//----------------------------- PromptdHandCard ----------------------------//
class PromptdHandCard {
  const PromptdHandCard({required this.id});

  // There is no card photo in the project yet. The sheet draws its own
  // placeholder. The id is what a placed slot stores.
  final String id;
}

//----------------------------- PromptdMatchSlot ---------------------------//
class PromptdMatchSlot {
  const PromptdMatchSlot({
    required this.playerId,
    required this.playerName,
    this.imagePath,
  });

  final String playerId;
  final String playerName;

  // Null until that player places a card. Reveal reads this path.
  final String? imagePath;
}

//--------------------------- PromptdMatchFixture --------------------------//
class PromptdMatchFixture {
  PromptdMatchFixture(
    List<PromptdMatchSlot> slots, {
    List<PromptdHandCard>? hand,
    DateTime? pickEndsAt,
    this.prompt = 'Oh man, I wish I could live this moment again.',
  }) : slots = List.unmodifiable(slots),
       hand = List.unmodifiable(hand ?? _hand),
       pickEndsAt =
           pickEndsAt ?? DateTime.now().add(const Duration(seconds: 20)) {
    if (slots.length < 2 || slots.length > 3) {
      throw ArgumentError.value(
        slots.length,
        'slots',
        'A match is two players or three.',
      );
    }
    final ids = slots.map((slot) => slot.playerId).toSet();
    if (ids.length != slots.length || ids.any((id) => id.isEmpty)) {
      throw ArgumentError('Each slot needs its own player id.');
    }
    if (this.hand.length != 7) {
      throw ArgumentError.value(
        this.hand.length,
        'hand',
        'A player holds seven cards.',
      );
    }
  }

  static const List<PromptdHandCard> _hand = [
    PromptdHandCard(id: 'card-1'),
    PromptdHandCard(id: 'card-2'),
    PromptdHandCard(id: 'card-3'),
    PromptdHandCard(id: 'card-4'),
    PromptdHandCard(id: 'card-5'),
    PromptdHandCard(id: 'card-6'),
    PromptdHandCard(id: 'card-7'),
  ];

  // Round 1 names from the matchup plan, so later rooms reuse this cast.
  factory PromptdMatchFixture.pair() {
    return PromptdMatchFixture(const [
      PromptdMatchSlot(playerId: 'amy', playerName: 'Amy'),
      PromptdMatchSlot(playerId: 'hugo', playerName: 'Hugo'),
    ]);
  }

  factory PromptdMatchFixture.throuple() {
    return PromptdMatchFixture(const [
      PromptdMatchSlot(playerId: 'ben', playerName: 'Ben'),
      PromptdMatchSlot(playerId: 'cal', playerName: 'Cal'),
      PromptdMatchSlot(playerId: 'dana', playerName: 'Dana'),
    ]);
  }

  final List<PromptdMatchSlot> slots;
  final List<PromptdHandCard> hand;
  final DateTime pickEndsAt;
  final String prompt;

  int get slotCount => slots.length;

  int secondsLeft(DateTime now) {
    final seconds = pickEndsAt.difference(now).inSeconds;
    if (seconds < 0) return 0;
    return seconds;
  }

  // Only the first slot changes. The other players' slots are copied through.
  PromptdMatchFixture placeCard(int index) {
    if (index < 0 || index >= hand.length) {
      throw ArgumentError.value(index, 'index', 'Pick a card from the hand.');
    }
    return _withFirstSlot(hand[index].id);
  }

  PromptdMatchFixture putCardBack() => _withFirstSlot(null);

  PromptdMatchFixture _withFirstSlot(String? imagePath) {
    final first = slots.first;
    return PromptdMatchFixture(
      [
        PromptdMatchSlot(
          playerId: first.playerId,
          playerName: first.playerName,
          imagePath: imagePath,
        ),
        ...slots.skip(1),
      ],
      hand: hand,
      pickEndsAt: pickEndsAt,
      prompt: prompt,
    );
  }
}
