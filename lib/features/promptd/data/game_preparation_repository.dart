import 'package:flutter/foundation.dart';
import 'dart:convert';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:http/http.dart' as http;
import 'package:socialdeck/config/local_gameplay.dart';

class GamePreparationException extends StateError {
  GamePreparationException(this.code, String message) : super(message);
  final String code;
}

// Callable adapter for Prompt'd gameplay endpoints: uses the local emulator
// when SOCIALDECK_LOCAL_GAMEPLAY is enabled, and cloud Functions otherwise.
class GamePreparationRepository {
  GamePreparationRepository({http.Client? client})
    : _client = client ?? http.Client();
  final http.Client _client;
  Future<Map<String, dynamic>> call(
    String function,
    String partyId, {
    Map<String, dynamic>? data,
  }) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) throw StateError('Sign in to start the game.');
    final projectId = FirebaseAuth.instance.app.options.projectId;
    final token = await user.getIdToken();
    final response = await _client
        .post(
          LocalGameplay.resolveEndpoint(projectId, function),
          headers: {
            'Content-Type': 'application/json',
            'Authorization': 'Bearer $token',
          },
          body: jsonEncode({
            'data':
                data ??
                {
                  'partyId': partyId,
                  if (function == 'startPromptdGame' &&
                      kDebugMode &&
                      const bool.fromEnvironment('PROMPTD_TEST_30_SECONDS'))
                    'testActionSeconds': 30,
                },
          }),
        )
        .timeout(
          Duration(
            seconds:
                function == 'managePromptdSharedMedia'
                    ? 90
                    : function == 'ensurePromptdPreparation'
                    ? 540
                    : function == 'getPromptdServerTime'
                    ? 5
                    : 15,
          ),
        );
    if (FirebaseAuth.instance.currentUser?.uid != user.uid) {
      throw StateError('Account changed.');
    }
    final json = jsonDecode(response.body) as Map<String, dynamic>;
    if (json['error'] != null) {
      throw GamePreparationException(
        (json['error'] as Map)['status'] as String? ?? 'UNKNOWN',
        (json['error'] as Map)['message'] as String? ??
            'Game preparation failed.',
      );
    }
    return Map<String, dynamic>.from(json['result'] as Map);
  }

  void close() => _client.close();
}
