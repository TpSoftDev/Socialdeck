// Select presentation from the saved phase, never from a remaining-time cutoff.
// 0 = game intro, 1 = round intro, 2 = hand/saved waiting screen.
int promptdPickingPlace({
  required int currentPlace,
  required bool startFinished,
  required DateTime? pickEndsAt,
}) {
  if (pickEndsAt != null) return 2;
  if (startFinished && currentPlace == 0) return 1;
  return currentPlace;
}
