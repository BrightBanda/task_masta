import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;

import '../../../core/api_config.dart';

class NotificationsException implements Exception {
  const NotificationsException(this.message);
  final String message;

  @override
  String toString() => message;
}

/// Tells the backend which Firebase Installation IDs should receive pushes.
class NotificationsApi {
  NotificationsApi(this._client);

  final http.Client _client;

  Map<String, String> get _headers => {
    'Content-Type': 'application/json',
    if (apiToken.isNotEmpty) 'Authorization': 'Bearer $apiToken',
  };

  Future<void> register(String fid) async {
    await _post('register', {'fid': fid, 'platform': 'android'});
  }

  Future<void> unregister(String fid) async {
    await _post('unregister', {'fid': fid, 'platform': 'android'});
  }

  /// Asks the server to send a test push to the registered devices.
  /// Returns a short status message on success.
  Future<String> sendTest() async {
    final data = await _post('test', const {});
    final sent = data['sent'];
    final detail = data['detail'];
    if (sent is int && sent > 0) {
      return 'Test notification sent to $sent device${sent == 1 ? '' : 's'}.';
    }
    if (detail is String && detail.isNotEmpty) return detail;
    return 'No devices are registered yet.';
  }

  Future<Map<String, dynamic>> _post(
    String path,
    Map<String, Object?> body,
  ) async {
    final http.Response response;
    try {
      response = await _client
          .post(
            Uri.parse('$apiBaseUrl/api/v1/notifications/$path'),
            headers: _headers,
            body: jsonEncode(body),
          )
          .timeout(const Duration(seconds: 20));
    } catch (_) {
      throw const NotificationsException(
        'Cannot reach the server. Check your internet connection.',
      );
    }

    final Object? data;
    try {
      data = jsonDecode(utf8.decode(response.bodyBytes));
    } on FormatException {
      throw const NotificationsException('The server sent an unreadable reply.');
    }
    if (response.statusCode != 200) {
      final detail = data is Map ? data['detail'] : null;
      throw NotificationsException(
        detail is String ? detail : 'Notification request failed.',
      );
    }
    return data is Map<String, dynamic> ? data : const {};
  }
}

final notificationsApiProvider = Provider<NotificationsApi>((ref) {
  final client = http.Client();
  ref.onDispose(client.close);
  return NotificationsApi(client);
});
