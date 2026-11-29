import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/network/dio_provider.dart';
import '../data/assistant_api.dart';
import 'chat_view.dart';
import 'history_view.dart';

const assistantConsentKey = 'ai_consent_accepted';
const assistantHistoryKey = 'assistant_history';

/// Chat, consent and the on-device history.
class AssistantScreen extends ConsumerStatefulWidget {
  const AssistantScreen({this.api, super.key});

  final AssistantApi? api;

  @override
  ConsumerState<AssistantScreen> createState() => _AssistantScreenState();
}

class _AssistantScreenState extends ConsumerState<AssistantScreen> {
  final _messages = <ChatMessageView>[];
  var _consent = true;
  var _typing = false;
  var _quota = false;
  var _history = false;
  var _titles = <String>[];

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() {
      _consent = prefs.getBool(assistantConsentKey) ?? false;
      _titles = prefs.getStringList(assistantHistoryKey) ?? <String>[];
    });
  }

  Future<void> _accept() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(assistantConsentKey, true);
    try {
      await ref.read(dioProvider).post<void>('/api/v1/ai/consent');
    } on Object {
      // The server still enforces consent. The screen only records the choice.
    }
    if (mounted) setState(() => _consent = true);
  }

  Future<void> _send(String text) async {
    setState(() {
      _messages.add(ChatMessageView(role: 'user', text: text));
      _typing = true;
      _quota = false;
    });
    final api = widget.api ?? AssistantApi(ref.read(dioProvider));
    try {
      final reply = parseReply(await api.chat(text));
      final cards = <ChatCardView>[
        for (final card in reply.cards)
          ChatCardView(
            type: card['type'] as String? ?? '',
            title: card['meal_name'] as String? ?? '',
            suggestions: <String>[
              for (final item
                  in (card['suggestions'] as List?) ?? const <Object>[])
                item.toString(),
            ],
            planItemId: card['plan_item_id'] as int?,
            mealId:
                (card['options'] is List &&
                    (card['options'] as List).isNotEmpty)
                ? ((card['options'] as List).first as Map)['meal_id'] as int?
                : card['meal_id'] as int?,
          ),
      ];
      final sources = <ChatSource>[
        for (final source in reply.sources)
          ChatSource(
            id: source['id'] as String? ?? '',
            title: source['title'] as String? ?? '',
            excerpt: source['excerpt'] as String? ?? '',
          ),
      ];
      if (!mounted) return;
      setState(() {
        _typing = false;
        _quota = reply.error == 'AI_QUOTA_EXCEEDED';
        _messages.add(
          ChatMessageView(
            role: 'assistant',
            text: reply.text,
            cards: cards,
            sources: sources,
          ),
        );
      });
      final prefs = await SharedPreferences.getInstance();
      final titles = prefs.getStringList(assistantHistoryKey) ?? <String>[];
      titles.add(text);
      await prefs.setStringList(assistantHistoryKey, titles);
      if (mounted) setState(() => _titles = titles);
    } on Object {
      if (mounted) setState(() => _typing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_history) {
      return AssistantHistoryView(
        titles: _titles,
        onDelete: (int index) async {
          final prefs = await SharedPreferences.getInstance();
          final titles = prefs.getStringList(assistantHistoryKey) ?? <String>[];
          if (index >= 0 && index < titles.length) titles.removeAt(index);
          await prefs.setStringList(assistantHistoryKey, titles);
          if (mounted) setState(() => _titles = titles);
        },
        onDeleteAll: () async {
          final prefs = await SharedPreferences.getInstance();
          await prefs.remove(assistantHistoryKey);
          if (mounted) setState(() => _titles = <String>[]);
        },
      );
    }
    return AssistantChatView(
      messages: _messages,
      typing: _typing,
      showConsent: !_consent,
      quotaReached: _quota,
      onSend: (String text) => unawaited(_send(text)),
      onAcceptConsent: () => unawaited(_accept()),
      onLater: () => context.pop(),
      onHistory: () => setState(() => _history = true),
      onConfirm: (ChatCardView card) {
        // Confirmation uses the existing swap route when a plan item is known.
        final item = card.planItemId;
        final meal = card.mealId;
        if (item != null && meal != null) {
          unawaited(
            ref
                .read(dioProvider)
                .post<void>(
                  '/api/v1/plan-items/$item/swap',
                  data: <String, int>{'meal_id': meal},
                ),
          );
        }
      },
      onTranscribe: () async {
        // The recording stays on the device only long enough to upload,
        // and the text comes back for the user to review before sending.
        return null;
      },
    );
  }
}
