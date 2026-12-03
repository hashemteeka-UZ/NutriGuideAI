import 'dart:convert';

import 'package:dio/dio.dart';

import 'sse.dart';

/// Posts a question and reads the SSE body. The audio is not kept.
class AssistantApi {
  const AssistantApi(this._dio);

  final Dio _dio;

  Future<List<SseEvent>> chat(String text, {String locale = 'ar'}) async {
    final response = await _dio.post<String>(
      '/api/v1/assistant/chat',
      data: <String, Object>{
        'messages': <Map<String, String>>[
          <String, String>{'role': 'user', 'text': text},
        ],
        'locale': locale,
      },
      options: Options(responseType: ResponseType.plain),
    );
    return parseSse(response.data ?? '');
  }

  Future<String> transcribe(List<int> bytes, {required int seconds}) async {
    final form = FormData.fromMap(<String, Object>{
      'audio': MultipartFile.fromBytes(bytes, filename: 'voice.m4a'),
      'duration_seconds': seconds,
    });
    final response = await _dio.post<Map<String, dynamic>>(
      '/api/v1/assistant/transcribe',
      data: form,
    );
    return response.data?['text'] as String? ?? '';
  }

  Future<void> feedback(String messageId, {required bool up}) {
    return _dio.post<void>(
      '/api/v1/assistant/feedback',
      data: <String, String>{
        'message_id': messageId,
        'rating': up ? 'up' : 'down',
      },
    );
  }
}

/// Turns SSE events into the text, cards and sources a bubble shows.
class ParsedReply {
  const ParsedReply({
    required this.text,
    required this.cards,
    required this.sources,
    this.error,
  });

  final String text;
  final List<Map<String, Object?>> cards;
  final List<Map<String, Object?>> sources;
  final String? error;
}

ParsedReply parseReply(List<SseEvent> events) {
  final text = StringBuffer();
  final cards = <Map<String, Object?>>[];
  final sources = <Map<String, Object?>>[];
  String? error;
  for (final event in events) {
    final Object? decoded = event.data.isEmpty ? null : jsonDecode(event.data);
    if (event.name == 'token' && decoded is Map) {
      text.write(decoded['text'] ?? '');
    } else if (event.name == 'card' && decoded is Map) {
      cards.add(decoded.cast<String, Object?>());
    } else if (event.name == 'sources' && decoded is Map) {
      final listed = decoded['sources'];
      if (listed is List) {
        for (final item in listed) {
          if (item is Map) sources.add(item.cast<String, Object?>());
        }
      }
    } else if (event.name == 'error' && decoded is Map) {
      error = decoded['code'] as String?;
    }
  }
  return ParsedReply(
    text: text.toString(),
    cards: cards,
    sources: sources,
    error: error,
  );
}
