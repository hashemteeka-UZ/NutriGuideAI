import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nutriguide/features/assistant/data/assistant_api.dart';
import 'package:nutriguide/features/assistant/data/sse.dart';
import 'package:nutriguide/features/assistant/presentation/chat_view.dart';
import 'package:nutriguide/features/assistant/presentation/history_view.dart';

import '../../support/pump_screen.dart';

void main() {
  test('sse events stay in order', () {
    final events = parseSse(
      'event: sources\n'
      'data: {"sources":[{"id":"who-sodium-2012"}]}\n'
      '\n'
      'event: token\n'
      'data: {"text":"أقل من 2 غ"}\n'
      '\n'
      'event: done\n'
      'data: {}\n'
      '\n',
    );
    expect(events.map((SseEvent event) => event.name), <String>[
      'sources',
      'token',
      'done',
    ]);
    final reply = parseReply(events);
    expect(reply.text, 'أقل من 2 غ');
    expect(reply.sources.single['id'], 'who-sodium-2012');
  });

  testWidgets('welcome chips and a reviewed voice transcript', (
    WidgetTester tester,
  ) async {
    String? sent;
    await pumpScreen(
      tester,
      AssistantChatView(
        messages: const <ChatMessageView>[],
        onSend: (String text) => sent = text,
        onTranscribe: () async => 'شن نتعشى',
      ),
    );
    expect(find.text('مرحبًا، أنا المرشد'), findsOneWidget);
    expect(find.text('كم الصوديوم المسموح؟'), findsOneWidget);
    await tester.tap(find.byKey(const Key('assistant-mic')));
    await tester.pump();
    expect(find.text('شن نتعشى'), findsOneWidget);
    expect(sent, isNull);
    await tester.tap(find.byKey(const Key('assistant-send')));
    await tester.pump();
    expect(sent, 'شن نتعشى');
  });

  testWidgets('source, urgent, meals and swap confirm', (
    WidgetTester tester,
  ) async {
    ChatCardView? confirmed;
    await pumpScreen(
      tester,
      AssistantChatView(
        messages: const <ChatMessageView>[
          ChatMessageView(
            role: 'assistant',
            text: 'أقل من 2 غرام صوديوم.',
            sources: <ChatSource>[
              ChatSource(
                id: 'who-sodium-2012',
                title: 'الصوديوم في اليوم',
                excerpt: 'أقل من 2 غرام',
              ),
            ],
            cards: <ChatCardView>[
              ChatCardView(type: 'urgent'),
              ChatCardView(
                type: 'out_of_scope',
                suggestions: <String>[
                  'كم الصوديوم؟',
                  'شن ناكل؟',
                  'كيف أقرأ البطاقة؟',
                ],
              ),
              ChatCardView(type: 'meal_list', title: 'عشا خفيف'),
              ChatCardView(
                type: 'swap_proposal',
                title: 'بدّل العشاء',
                planItemId: 7,
                mealId: 3,
              ),
            ],
          ),
        ],
        onSend: (_) {},
        onConfirm: (ChatCardView card) => confirmed = card,
      ),
      logicalSize: const Size(320, 900),
    );
    expect(find.byKey(const Key('source-who-sodium-2012')), findsOneWidget);
    await tester.tap(find.byKey(const Key('source-who-sodium-2012')));
    await tester.pumpAndSettle();
    expect(find.text('أقل من 2 غرام'), findsOneWidget);
    await tester.tap(find.byType(ModalBarrier).first);
    await tester.pumpAndSettle();
    expect(find.text('اتصال بالإسعاف 191'), findsOneWidget);
    expect(find.byKey(const Key('card-meals')), findsOneWidget);
    await tester.ensureVisible(find.byKey(const Key('card-swap-confirm')));
    expect(find.text('BREAKFAST'), findsNothing);
    await tester.tap(find.byKey(const Key('card-swap-confirm')));
    await tester.pump();
    expect(confirmed?.planItemId, 7);
    expect(confirmed?.mealId, 3);
    expect(find.text('تم الاستبدال'), findsOneWidget);
  });

  testWidgets('history deletes one conversation and all of them', (
    WidgetTester tester,
  ) async {
    var titles = <String>['سؤال الصوديوم', 'سؤال العشاء'];
    await tester.pumpWidget(const SizedBox.shrink());
    Future<void> pump() {
      return pumpScreen(
        tester,
        AssistantHistoryView(
          titles: titles,
          onDelete: (int index) =>
              titles = <String>[...titles]..removeAt(index),
          onDeleteAll: () => titles = <String>[],
        ),
      );
    }

    await pump();
    expect(find.text('سؤال الصوديوم'), findsOneWidget);
    await tester.tap(find.byKey(const Key('history-delete-0')));
    await pump();
    expect(find.text('سؤال الصوديوم'), findsNothing);
    await tester.tap(find.byKey(const Key('assistant-delete-all')));
    await pump();
    expect(find.text('سؤال العشاء'), findsNothing);
  });
}
