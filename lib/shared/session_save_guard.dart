import 'package:flutter/foundation.dart';

/// Keeps debug account changes from interrupting identity-bound card saves.
class SessionSaveGuard extends ChangeNotifier {
  static final instance = SessionSaveGuard();
  int _pending = 0;
  bool get saving => _pending > 0;
  Future<T> run<T>(Future<T> Function() save) async {
    _pending++;
    notifyListeners();
    try {
      return await save();
    } finally {
      _pending--;
      notifyListeners();
    }
  }
}
