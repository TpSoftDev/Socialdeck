import 'package:cloud_firestore/cloud_firestore.dart';

/// Cached membership is not current permission evidence. A cache event on
/// the first load must not fail the listener, or Home never shows the party
/// card. Skip it and keep waiting for the server snapshot.
Stream<DocumentSnapshot<T>> serverConfirmedSnapshots<T>(
  Stream<DocumentSnapshot<T>> source,
) => source.where((snapshot) => !snapshot.metadata.isFromCache);
