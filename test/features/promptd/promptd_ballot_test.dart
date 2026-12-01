/*------------------------- promptd_ballot_test.dart -----------------------*/
// A player listed on the match cannot vote. Everyone else with an id can.
// The server repeats this check. This test covers the phone's copy.
//
// Usage:
//   flutter test test/features/promptd/promptd_ballot_test.dart
/*--------------------------------------------------------------------------*/

//-------------------------------- Imports --------------------------------//
import 'package:flutter_test/flutter_test.dart';
import 'package:socialdeck/features/promptd/domain/promptd_ballot.dart';

//--------------------------------- Tests ---------------------------------//
void main() {
  const players = ['ada', 'ben'];

  test('a voter outside the match may vote', () {
    expect(promptdCanVote(matchPlayers: players, voterId: 'cy'), isTrue);
  });

  test('a player in the match cannot vote', () {
    expect(promptdCanVote(matchPlayers: players, voterId: 'ada'), isFalse);
    expect(promptdCanVote(matchPlayers: players, voterId: 'ben'), isFalse);
  });

  test('an empty voter id cannot vote', () {
    expect(promptdCanVote(matchPlayers: players, voterId: ''), isFalse);
  });
}
