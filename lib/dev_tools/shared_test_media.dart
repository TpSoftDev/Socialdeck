import 'dart:convert';
import 'dart:typed_data';
import 'package:socialdeck/features/promptd/data/game_preparation_repository.dart';

class SharedTestMedia {
  static bool applies(String uid) => uid.startsWith('promptd-shared-');
  static Future<String> upload(String path, Uint8List bytes) async {
    final api = GamePreparationRepository();
    try {
      final result = await api.call(
        'managePromptdSharedMedia',
        '',
        data: {'action': 'upload', 'path': path, 'base64': base64Encode(bytes)},
      );
      return result['imageUrl'] as String;
    } finally {
      api.close();
    }
  }

  static Future<void> clear(String partyId, String uid) async {
    final api = GamePreparationRepository();
    try {
      await api.call(
        'managePromptdSharedMedia',
        '',
        data: {'action': 'clear', 'path': 'partySessionsMedia/$partyId/$uid/'},
      );
    } finally {
      api.close();
    }
  }
}
