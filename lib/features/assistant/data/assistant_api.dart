import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:intl/intl.dart';

import '../../../core/database/app_database.dart';
import '../../../core/dates.dart';
import '../domain/proposal.dart';

/// The hosted backend. Override with `--dart-define=API_BASE_URL=...`.
const _baseUrl = String.fromEnvironment(
  'API_BASE_URL',
  defaultValue: 'https://taskmasta-api.onrender.com',
);
const _token = String.fromEnvironment('API_TOKEN');

class AssistantException implements Exception {
  const AssistantException(this.message);
  final String message;

  @override
  String toString() => message;
}

/// Talks to the TaskMasta backend. The AI provider key lives only there.
class AssistantApi {
  AssistantApi(this._client);

  final http.Client _client;

  Future<Proposal> interpret(String text) => _post('interpret', {'text': text});

  Future<Proposal> chat(
    String message, {
    required List<Task> tasks,
    required List<ChatMessage> history,
  }) =>
      _post('chat', {
        'message': message,
        'history': [
          for (final m in history) {'role': m.role.name, 'content': m.content},
        ],
        'tasks': [
          for (final t in tasks)
            {
              'id': t.id,
              'title': t.title,
              'status': t.status.name,
              'priority': t.priority.name,
              'category': t.category,
              'dueDate': t.dueDate,
              'scheduledAt': t.scheduledAt == null
                  ? null
                  : DateFormat("yyyy-MM-dd'T'HH:mm").format(t.scheduledAt!),
            },
        ],
      });

  Future<Proposal> background(
    String message, {
    required List<Task> tasks,
    required List<ChatMessage> history,
  }) =>
      _post('background', {
        'message': message,
        'history': [
          for (final m in history) {'role': m.role.name, 'content': m.content},
        ],
        'tasks': [
          for (final t in tasks)
            {
              'id': t.id,
              'title': t.title,
              'status': t.status.name,
              'priority': t.priority.name,
              'category': t.category,
              'dueDate': t.dueDate,
              'scheduledAt': t.scheduledAt == null
                  ? null
                  : DateFormat("yyyy-MM-dd'T'HH:mm").format(t.scheduledAt!),
            },
        ],
      });

  Future<Proposal> _post(String path, Map<String, Object?> body) async {
    final http.Response response;
    try {
      response = await _client
          .post(
            Uri.parse('$_baseUrl/api/v1/assistant/$path'),
            headers: {
              'Content-Type': 'application/json',
              if (_token.isNotEmpty) 'Authorization': 'Bearer $_token',
            },
            body: jsonEncode({...body, 'today': dateKey(DateTime.now())}),
          )
          .timeout(const Duration(seconds: 200));
    } catch (_) {
      throw const AssistantException(
        'Cannot reach the assistant. Check your internet connection and try again.',
      );
    }

    final Object? data;
    try {
      data = jsonDecode(utf8.decode(response.bodyBytes));
    } on FormatException {
      throw const AssistantException('The assistant sent an unreadable reply.');
    }
    if (response.statusCode != 200 || data is! Map<String, dynamic>) {
      final detail = data is Map ? data['detail'] : null;
      throw AssistantException(
        detail is String ? detail : 'The assistant request failed.',
      );
    }
    try {
      return Proposal.fromJson(data);
    } on FormatException catch (e) {
      throw AssistantException(e.message);
    }
  }
}

final assistantApiProvider = Provider<AssistantApi>((ref) {
  final client = http.Client();
  ref.onDispose(client.close);
  return AssistantApi(client);
});
