/*----------------------- promptd_room_fixture.dart ------------------------*/
// PromptdRoomFixture is one round held in memory for a room of 4 or 5.
// This phone is Amy. Every other slot already has a card id, so her place
// can close the round. The result is the match list, not a server write.
//
// Usage:
//   PromptdRoomFixture.four()
//   PromptdRoomFixture.five()
//   room.placeCard(0).payload
/*--------------------------------------------------------------------------*/

import 'package:socialdeck/features/promptd/domain/promptd_match_fixture.dart';

//---------------------------- PromptdPlacedMatch ---------------------------//
class PromptdPlacedMatch {
  const PromptdPlacedMatch({
    required this.promptId,
    required this.slots,
    this.matchId = '',
  });

  // Firestore document id, r1m1 and so on. Empty on an in-memory fixture.
  final String matchId;
  final String promptId;
  final List<PromptdMatchSlot> slots;
}

//---------------------------- PromptdRoomFixture ---------------------------//
class PromptdRoomFixture {
  PromptdRoomFixture({
    required this.mine,
    required this.minePromptId,
    required List<PromptdPlacedMatch> others,
  }) : others = List.unmodifiable(others);

  // Round 1, straight across. Seats 1–4: Amy–Dana and Ben–Cal.
  factory PromptdRoomFixture.four() {
    return PromptdRoomFixture(
      mine: PromptdMatchFixture(const [
        PromptdMatchSlot(playerId: 'amy', playerName: 'Amy'),
        PromptdMatchSlot(
          playerId: 'dana',
          playerName: 'Dana',
          imagePath: 'dana-card',
        ),
      ]),
      minePromptId: 'prompt-1',
      others: const [
        PromptdPlacedMatch(
          promptId: 'prompt-2',
          slots: [
            PromptdMatchSlot(
              playerId: 'ben',
              playerName: 'Ben',
              imagePath: 'ben-card',
            ),
            PromptdMatchSlot(
              playerId: 'cal',
              playerName: 'Cal',
              imagePath: 'cal-card',
            ),
          ],
        ),
      ],
    );
  }

  // Round 1 for five seats: Amy–Eli, and Ben, Cal, and Dana together.
  factory PromptdRoomFixture.five() {
    return PromptdRoomFixture(
      mine: PromptdMatchFixture(const [
        PromptdMatchSlot(playerId: 'amy', playerName: 'Amy'),
        PromptdMatchSlot(
          playerId: 'eli',
          playerName: 'Eli',
          imagePath: 'eli-card',
        ),
      ]),
      minePromptId: 'prompt-1',
      others: const [
        PromptdPlacedMatch(
          promptId: 'prompt-2',
          slots: [
            PromptdMatchSlot(
              playerId: 'ben',
              playerName: 'Ben',
              imagePath: 'ben-card',
            ),
            PromptdMatchSlot(
              playerId: 'cal',
              playerName: 'Cal',
              imagePath: 'cal-card',
            ),
            PromptdMatchSlot(
              playerId: 'dana',
              playerName: 'Dana',
              imagePath: 'dana-card',
            ),
          ],
        ),
      ],
    );
  }

  final PromptdMatchFixture mine;
  final String minePromptId;
  final List<PromptdPlacedMatch> others;

  List<PromptdPlacedMatch> get payload => [
    PromptdPlacedMatch(promptId: minePromptId, slots: mine.slots),
    ...others,
  ];

  PromptdRoomFixture placeCard(int index) {
    return PromptdRoomFixture(
      mine: mine.placeCard(index),
      minePromptId: minePromptId,
      others: others,
    );
  }

  PromptdRoomFixture putCardBack() {
    return PromptdRoomFixture(
      mine: mine.putCardBack(),
      minePromptId: minePromptId,
      others: others,
    );
  }
}
