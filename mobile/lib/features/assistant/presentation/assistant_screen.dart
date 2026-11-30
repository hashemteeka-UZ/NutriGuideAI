import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/l10n/app_localizations.dart';
import '../../../core/network/dio_provider.dart';
import '../../plan/data/plan_providers.dart';
import '../../plan/domain/plan.dart';
import '../data/assistant_api.dart';
import '../data/assistant_history_store.dart';
import '../data/record_voice_capture.dart';
import '../data/voice_capture.dart';
import 'chat_view.dart';
import 'history_view.dart';
import 'voice_controller.dart';

const assistantConsentKey = 'ai_consent_accepted';
const assistantMicRationaleKey = 'ng.mic.rationale_seen';

/// Chat, consent and the on-device history.
class AssistantScreen extends ConsumerStatefulWidget {
  const AssistantScreen({this.api, this.capture, super.key});

  final AssistantApi? api;
  final VoiceCapture? capture;

  @override
  ConsumerState<AssistantScreen> createState() => _AssistantScreenState();
}

class _AssistantScreenState extends ConsumerState<AssistantScreen> {
  final _messages = <ChatMessageView>[];
  var _consent = true;
  var _typing = false;
  var _quota = false;
  var _history = false;
  var _conversations = <ConversationSummary>[];
  int? _conversationId;
  VoiceController? _voice;
  var _listen = false;
  var _listenStarted = false;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _listen = GoRouterState.of(context).uri.queryParameters['listen'] == '1';
  }

  @override
  void dispose() {
    _voice?.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    _voice = VoiceController(
      capture: widget.capture ?? RecordVoiceCapture(),
      rationaleSeen: prefs.getBool(assistantMicRationaleKey) ?? false,
      onRationaleAccepted: () => unawaited(_rememberMic()),
      transcribe: (VoiceClip clip) async {
        final bytes = await File(clip.path).readAsBytes();
        final api = widget.api ?? AssistantApi(ref.read(dioProvider));
        return api.transcribe(bytes, seconds: clip.seconds);
      },
    );
    setState(() {
      _consent = prefs.getBool(assistantConsentKey) ?? false;
    });
    await _refreshHistory();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _maybeListen();
    });
  }

  AssistantHistoryStore get _store => ref.read(assistantHistoryStoreProvider);

  Future<void> _refreshHistory() async {
    try {
      final conversations = await _store.conversations();
      if (mounted) setState(() => _conversations = conversations);
    } on Object {
      // History is a convenience; the chat still works without it.
    }
  }

  Future<void> _open(int id) async {
    final messages = await _store.messages(id);
    if (!mounted) return;
    setState(() {
      _conversationId = id;
      _messages
        ..clear()
        ..addAll(messages);
      _history = false;
    });
  }

  Future<void> _rememberMic() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(assistantMicRationaleKey, true);
  }

  void _maybeListen() {
    final voice = _voice;
    if (voice == null || !_listen || !_consent || _listenStarted) return;
    _listenStarted = true;
    unawaited(voice.tap());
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
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _maybeListen();
    });
  }

  Future<void> _send(String text) async {
    final question = ChatMessageView(role: 'user', text: text);
    setState(() {
      _messages.add(question);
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
            meals: chatMeals(card['meals'] ?? card['options']),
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
      final answer = ChatMessageView(
        role: 'assistant',
        text: reply.text,
        cards: cards,
        sources: sources,
      );
      setState(() {
        _typing = false;
        _quota = reply.error == 'AI_QUOTA_EXCEEDED';
        _messages.add(answer);
      });
      _conversationId = await _store.addExchange(
        conversationId: _conversationId,
        question: question,
        reply: answer,
      );
      await _refreshHistory();
    } on Object {
      if (mounted) setState(() => _typing = false);
    }
  }

  void _newChat() {
    setState(() {
      _messages.clear();
      _conversationId = null;
      _quota = false;
    });
  }

  Future<bool> _confirmSwap(ChatCardView card) async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final item = card.planItemId;
    final meal = card.mealId;
    if (item == null || item == 0 || meal == null) return false;
    try {
      await ref
          .read(planRepositoryProvider)
          .swap(planItemId: item, mealId: meal);
      return true;
    } on PlanRequestException catch (error) {
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            error.code == 'SWAP_REJECTED'
                ? l10n.assistantSwapRejected
                : l10n.assistantSwapFailed,
          ),
        ),
      );
    } on Object {
      messenger.showSnackBar(SnackBar(content: Text(l10n.assistantSwapFailed)));
    }
    return false;
  }

  void _rate(bool up) {
    final id = 'c${_conversationId ?? 0}-m${_messages.length}';
    unawaited(
      ref
          .read(dioProvider)
          .post<void>(
            '/api/v1/assistant/feedback',
            data: <String, String>{
              'message_id': id,
              'rating': up ? 'up' : 'down',
            },
          )
          .then<void>((_) {}, onError: (Object _) {}),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_history) {
      return PopScope(
        canPop: false,
        onPopInvokedWithResult: (bool didPop, Object? _) {
          if (!didPop) setState(() => _history = false);
        },
        child: AssistantHistoryView(
          conversations: _conversations,
          onBack: () => setState(() => _history = false),
          onOpen: (int id) => unawaited(_open(id)),
          onDelete: (int id) async {
            await _store.delete(id);
            if (_conversationId == id) _conversationId = null;
            await _refreshHistory();
          },
          onDeleteAll: () async {
            await _store.deleteAll();
            _conversationId = null;
            await _refreshHistory();
          },
        ),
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
      onNewChat: _newChat,
      onRate: _rate,
      voice: _voice,
      onConfirm: _confirmSwap,
    );
  }
}

/// Meals of a find_meals card or the options of a swap card.
List<ChatMealOption> chatMeals(Object? raw) {
  return <ChatMealOption>[
    if (raw is List)
      for (final item in raw)
        if (item is Map && item['meal_id'] is int)
          ChatMealOption(
            mealId: item['meal_id'] as int,
            name: item['meal_name'] as String? ?? '',
            kcal: (item['kcal'] as num?)?.round(),
          ),
  ];
}
