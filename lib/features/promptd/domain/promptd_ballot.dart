/*-------------------------- promptd_ballot.dart ---------------------------*/
// Who may store a ballot for one match. The phone can skip a tap the
// server will reject. The server still checks.
//
// Usage:
//   promptdCanVote(matchPlayers: players, voterId: uid)
/*--------------------------------------------------------------------------*/

//----------------------------- promptdCanVote ------------------------------//
/// A player in the match cannot vote on it.
bool promptdCanVote({
  required List<String> matchPlayers,
  required String voterId,
}) {
  return voterId.isNotEmpty && !matchPlayers.contains(voterId);
}
