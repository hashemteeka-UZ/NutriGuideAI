import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/api/generated/models/lesson_task_view_type.dart';
import '../../../core/api/generated/models/lesson_today.dart' as api;
import '../../../core/locale/locale_controller.dart';
import '../../../core/network/dio_provider.dart';
import '../domain/lesson.dart';

/// `GET /lessons/today` and `POST /lessons/{id}/progress`, in the app's
/// language.
class LessonsApi {
  LessonsApi(this._dio);

  final Dio _dio;

  Future<LessonToday> today(String lang) async {
    final response = await _dio.get<Object>(
      '/api/v1/lessons/today',
      queryParameters: <String, String>{'lang': lang},
    );
    return _parse(response.data);
  }

  Future<LessonToday> progress(
    String id,
    String lang, {
    int? quizAnswer,
  }) async {
    final response = await _dio.post<Object>(
      '/api/v1/lessons/$id/progress',
      queryParameters: <String, String>{'lang': lang},
      data: <String, Object?>{'quiz_answer': quizAnswer},
    );
    return _parse(response.data);
  }

  LessonToday _parse(Object? data) {
    if (data is! Map) {
      throw const FormatException('lesson');
    }
    return lessonToday(api.LessonToday.fromJson(data.cast<String, Object?>()));
  }
}

LessonToday lessonToday(api.LessonToday view) {
  final lesson = view.lesson;
  return LessonToday(
    reason: view.reason.json ?? 'NEXT',
    lesson: lesson == null
        ? null
        : Lesson(
            id: lesson.id,
            track: lesson.track.json ?? 'GENERAL',
            title: lesson.title,
            cards: <LessonCard>[
              for (final card in lesson.cards)
                LessonCard(text: card.text, icon: card.icon),
            ],
            takeaway: lesson.takeaway,
            quiz: LessonQuiz(
              question: lesson.quiz.question,
              options: lesson.quiz.options,
              correct: lesson.quiz.correct,
              explain: lesson.quiz.explain,
            ),
            task: LessonTask(
              type: switch (lesson.task.type) {
                LessonTaskViewType.logReadingMorning =>
                  LessonTaskType.logReadingMorning,
                LessonTaskViewType.sodiumUnder => LessonTaskType.sodiumUnder,
                LessonTaskViewType.logAllMeals => LessonTaskType.logAllMeals,
                LessonTaskViewType.waterGoal => LessonTaskType.waterGoal,
                LessonTaskViewType.postMealGlucose =>
                  LessonTaskType.postMealGlucose,
                LessonTaskViewType.$unknown => LessonTaskType.unknown,
              },
              maxMg: lesson.task.maxMg,
              done: lesson.task.done,
            ),
            sourceName: lesson.sourceName,
            sourceUrl: lesson.sourceUrl,
            completed: lesson.completed,
            quizCorrect: lesson.quizCorrect,
          ),
  );
}

final lessonsApiProvider = Provider<LessonsApi>((ref) {
  return LessonsApi(ref.watch(dioProvider));
});

/// Null offline: the Today card stays hidden.
final lessonTodayProvider = FutureProvider.autoDispose<LessonToday?>((
  ref,
) async {
  final lang = ref.watch(localeProvider).languageCode;
  try {
    return await ref.watch(lessonsApiProvider).today(lang);
  } on Object {
    return null;
  }
});

/// Records the finished lesson and the quiz answer, then refreshes the card.
final lessonProgressProvider =
    Provider<Future<LessonToday> Function(String id, {int? quizAnswer})>((ref) {
      return (String id, {int? quizAnswer}) async {
        final lang = ref.read(localeProvider).languageCode;
        final result = await ref
            .read(lessonsApiProvider)
            .progress(id, lang, quizAnswer: quizAnswer);
        ref.invalidate(lessonTodayProvider);
        return result;
      };
    });
