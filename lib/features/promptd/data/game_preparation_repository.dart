import 'dart:convert';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:http/http.dart' as http;
import 'package:socialdeck/config/local_gameplay.dart';

// Callable adapter for Prompt'd gameplay endpoints: uses the local emulator
// when SOCIALDECK_LOCAL_GAMEPLAY is enabled, and cloud Functions otherwise.
class GamePreparationRepository {
  GamePreparationRepository({http.Client? client})
    : _client = client ?? http.Client();
  final http.Client _client;
  Future<Map<String, dynamic>> call(String function, String partyId) async {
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
            'data': {'partyId': partyId},
          }),
        )
        .timeout(const Duration(seconds: 15));
    if (FirebaseAuth.instance.currentUser?.uid != user.uid) {
      throw StateError('Account changed.');
    }
    final json = jsonDecode(response.body) as Map<String, dynamic>;
    if (json['error'] != null) {
      throw StateError(
        (json['error'] as Map)['message'] as String? ??
            'Game preparation failed.',
      );
    }
    return Map<String, dynamic>.from(json['result'] as Map);
  }

  void close() => _client.close();
}
