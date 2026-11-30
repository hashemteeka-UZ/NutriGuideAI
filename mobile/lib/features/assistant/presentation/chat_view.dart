import 'package:flutter/material.dart';

import '../../../core/emergency.dart';
import '../../../core/l10n/app_localizations.dart';
import '../../../core/theme/app_colors.dart';
import '../../assistant/presentation/ai_consent_screen.dart';
import 'voice_controller.dart';

/// A card the assistant can show under a reply.
class ChatCardView {
  const ChatCardView({
    required this.type,
    this.title = '',
    this.suggestions = const <String>[],
    this.planItemId,
    this.mealId,
  });

  final String type;
  final String title;
  final List<String> suggestions;
  final int? planItemId;
  final int? mealId;
}

/// One source chip.
class ChatSource {
  const ChatSource({
    required this.id,
    required this.title,
    required this.excerpt,
  });

  final String id;
  final String title;
  final String excerpt;
}

/// One bubble.
class ChatMessageView {
  const ChatMessageView({
    required this.role,
    required this.text,
    this.cards = const <ChatCardView>[],
    this.sources = const <ChatSource>[],
  });

  final String role;
  final String text;
  final List<ChatCardView> cards;
  final List<ChatSource> sources;
}

/// The chat surface. Tests pass the messages in; the route fills them from the API.
class AssistantChatView extends StatefulWidget {
  const AssistantChatView({
    required this.messages,
    required this.onSend,
    this.typing = false,
    this.showConsent = false,
    this.quotaReached = false,
    this.onAcceptConsent,
    this.onLater,
    this.onConfirm,
    this.onTranscribe,
    this.onRate,
    this.onHistory,
    this.voice,
    super.key,
  });

  final List<ChatMessageView> messages;
  final ValueChanged<String> onSend;
  final bool typing;
  final bool showConsent;
  final bool quotaReached;
  final VoidCallback? onAcceptConsent;
  final VoidCallback? onLater;
  final ValueChanged<ChatCardView>? onConfirm;
  final Future<String?> Function()? onTranscribe;
  final ValueChanged<bool>? onRate;
  final VoidCallback? onHistory;
  final VoiceController? voice;

  @override
  State<AssistantChatView> createState() => _AssistantChatViewState();
}

class _AssistantChatViewState extends State<AssistantChatView> {
  final _input = TextEditingController();
  final _confirmed = <int>{};

  @override
  void initState() {
    super.initState();
    widget.voice?.addListener(_onVoice);
    final voice = widget.voice;
    if (voice != null && voice.autoStart) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) voice.tap();
      });
    }
  }

  void _onVoice() {
    final text = widget.voice?.transcript;
    if (text != null && text.isNotEmpty && _input.text != text) {
      _input.text = text;
    }
    setState(() {});
  }

  @override
  void dispose() {
    widget.voice?.removeListener(_onVoice);
    _input.dispose();
    super.dispose();
  }

  String _clock(Duration elapsed) {
    final seconds = elapsed.inSeconds.clamp(0, 60);
    final rest = (seconds % 60).toString().padLeft(2, '0');
    return '${seconds ~/ 60}:$rest';
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    if (widget.showConsent) {
      return AiConsentScreen(
        onAccept: widget.onAcceptConsent ?? () {},
        onLater: widget.onLater ?? () {},
      );
    }
    final voice = widget.voice;
    if (voice != null && voice.showingRationale) {
      return _MicRationale(
        onContinue: voice.acceptRationale,
        onLater: voice.dismissRationale,
      );
    }
    final suggestions = <String>[
      l10n.assistantChipKcal,
      l10n.assistantChipNext,
      l10n.assistantChipReading,
      l10n.assistantChipSodium,
    ];
    return Scaffold(
      body: Column(
        children: <Widget>[
          Expanded(
            child: ListView(
              key: const Key('assistant-thread'),
              padding: const EdgeInsets.all(16),
              children: <Widget>[
                if (widget.messages.isEmpty) ...<Widget>[
                  Text(
                    l10n.assistantWelcome,
                    key: const Key('assistant-welcome'),
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: <Widget>[
                      for (final chip in suggestions)
                        ActionChip(
                          label: Text(chip),
                          onPressed: () => widget.onSend(chip),
                        ),
                    ],
                  ),
                ],
                for (final message in widget.messages) ...<Widget>[
                  Align(
                    alignment: message.role == 'user'
                        ? AlignmentDirectional.centerEnd
                        : AlignmentDirectional.centerStart,
                    child: Container(
                      key: Key('bubble-${message.role}'),
                      margin: const EdgeInsets.only(bottom: 8),
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Text(message.text),
                    ),
                  ),
                  for (final source in message.sources)
                    ActionChip(
                      key: Key('source-${source.id}'),
                      label: Text(source.title),
                      onPressed: () {
                        showModalBottomSheet<void>(
                          context: context,
                          builder: (BuildContext sheet) {
                            return Padding(
                              padding: const EdgeInsets.all(16),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: <Widget>[
                                  Text(
                                    source.title,
                                    key: const Key('source-title'),
                                  ),
                                  Text(source.excerpt),
                                ],
                              ),
                            );
                          },
                        );
                      },
                    ),
                  for (final card in message.cards) _card(context, l10n, card),
                ],
                if (widget.typing)
                  Text(
                    l10n.assistantTyping,
                    key: const Key('assistant-typing'),
                  ),
                if (widget.quotaReached)
                  Text(l10n.assistantQuota, key: const Key('assistant-quota')),
                if (widget.messages.isNotEmpty)
                  Row(
                    children: <Widget>[
                      IconButton(
                        key: const Key('assistant-up'),
                        onPressed: () => widget.onRate?.call(true),
                        icon: const Icon(Icons.thumb_up_outlined),
                      ),
                      IconButton(
                        key: const Key('assistant-down'),
                        onPressed: () => widget.onRate?.call(false),
                        icon: const Icon(Icons.thumb_down_outlined),
                      ),
                    ],
                  ),
              ],
            ),
          ),
          if (voice != null && voice.recording)
            Row(
              key: const Key('assistant-recording'),
              children: <Widget>[
                const SizedBox(width: 12),
                Text(_clock(voice.elapsed), key: const Key('assistant-timer')),
                const Spacer(),
                TextButton(
                  key: const Key('assistant-voice-cancel'),
                  onPressed: voice.cancel,
                  child: Text(l10n.assistantCancel),
                ),
              ],
            ),
          if (voice != null && voice.denied)
            Text(
              l10n.assistantMicDenied,
              key: const Key('assistant-mic-denied'),
            ),
          Row(
            children: <Widget>[
              IconButton(
                key: const Key('assistant-history'),
                onPressed: widget.onHistory,
                icon: const Icon(Icons.history),
              ),
              IconButton(
                key: const Key('assistant-mic'),
                tooltip: l10n.assistantMic,
                onPressed: voice != null
                    ? () => voice.tap()
                    : widget.onTranscribe == null
                    ? null
                    : () async {
                        final text = await widget.onTranscribe!();
                        if (text != null && text.isNotEmpty) {
                          _input.text = text;
                          setState(() {});
                        }
                      },
                icon: Icon(
                  voice != null && voice.recording
                      ? Icons.stop_rounded
                      : Icons.mic_rounded,
                ),
              ),
              Expanded(
                child: TextField(
                  key: const Key('assistant-input'),
                  controller: _input,
                  decoration: InputDecoration(hintText: l10n.assistantHint),
                ),
              ),
              IconButton(
                key: const Key('assistant-send'),
                tooltip: l10n.assistantSend,
                onPressed: () {
                  final text = _input.text.trim();
                  if (text.isEmpty) return;
                  widget.onSend(text);
                  _input.clear();
                },
                icon: const Icon(Icons.send),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _card(BuildContext context, AppLocalizations l10n, ChatCardView card) {
    if (card.type == 'urgent') {
      return Card(
        key: const Key('card-urgent'),
        color: Theme.of(context).colorScheme.errorContainer,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(l10n.assistantUrgent),
              TextButton(
                key: const Key('card-urgent-call'),
                onPressed: () => dialEmergency(),
                child: Text(
                  ambulanceActionLabel(
                    arabic: l10n.localeName.startsWith('ar'),
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }
    if (card.type == 'out_of_scope') {
      return Card(
        key: const Key('card-out'),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Wrap(
            spacing: 8,
            children: <Widget>[
              for (final suggestion in card.suggestions)
                ActionChip(
                  label: Text(suggestion),
                  onPressed: () => widget.onSend(suggestion),
                ),
            ],
          ),
        ),
      );
    }
    if (card.type == 'meal_list') {
      return Card(
        key: const Key('card-meals'),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Text(card.title.isEmpty ? l10n.assistantChipNext : card.title),
        ),
      );
    }
    if (card.type == 'swap_proposal') {
      final done = _confirmed.contains(card.planItemId);
      return Card(
        key: const Key('card-swap'),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(done ? l10n.assistantSwapDone : card.title),
              if (!done)
                TextButton(
                  key: const Key('card-swap-confirm'),
                  onPressed: () {
                    widget.onConfirm?.call(card);
                    setState(() => _confirmed.add(card.planItemId ?? 0));
                  },
                  child: Text(l10n.assistantConfirm),
                ),
            ],
          ),
        ),
      );
    }
    return const SizedBox.shrink();
  }
}

class _MicRationale extends StatelessWidget {
  const _MicRationale({required this.onContinue, required this.onLater});

  final Future<void> Function() onContinue;
  final VoidCallback onLater;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    return Scaffold(
      key: const Key('assistant-mic-rationale'),
      backgroundColor: colors.bg,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(24, 12, 24, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              const Spacer(),
              Center(
                child: Container(
                  width: 132,
                  height: 132,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: colors.heroGradient,
                  ),
                  alignment: Alignment.center,
                  child: const Icon(
                    Icons.mic_rounded,
                    size: 64,
                    color: Colors.white,
                  ),
                ),
              ),
              const SizedBox(height: 24),
              Text(
                l10n.assistantMicWhyTitle,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 21,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 10),
              Text(
                l10n.assistantMicWhyBody,
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 15, color: colors.fg2),
              ),
              const Spacer(),
              FilledButton(
                key: const Key('assistant-mic-continue'),
                style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(52),
                ),
                onPressed: () => onContinue(),
                child: Text(l10n.cameraAllow),
              ),
              const SizedBox(height: 8),
              TextButton(
                key: const Key('assistant-mic-later'),
                style: TextButton.styleFrom(
                  minimumSize: const Size.fromHeight(48),
                ),
                onPressed: onLater,
                child: Text(l10n.aiConsentLater),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
