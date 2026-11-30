// coverage:ignore-file
// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, unused_import, invalid_annotation_target, unnecessary_import

import 'package:dio/dio.dart';
import 'package:retrofit/retrofit.dart';

import '../models/lang.dart';
import '../models/lesson_progress.dart';
import '../models/lesson_today.dart';

part 'lessons_client.g.dart';

@RestApi()
abstract class LessonsClient {
  factory LessonsClient(Dio dio, {String? baseUrl}) = _LessonsClient;

  /// Get Lesson Today.
  ///
  /// Today's lesson for the user's conditions (GENERAL for none): a data trigger first (yesterday's sodium over 2,000 mg, or an after-meal glucose of 180 mg/dL or more in the last 3 days), then a lesson whose quiz was wrong 3 or more days ago, then the next unread lesson. The same lesson is returned all day. task.done is checked from the user's own logs and readings.
  /// Error codes: UNAUTHORIZED, PROFILE_NOT_FOUND.
  @GET('/api/v1/lessons/today')
  Future<LessonToday> getLessonToday({
    @Query('lang') Lang? lang = Lang.ar,
  });

  /// Post Lesson Progress.
  ///
  /// Marks the lesson finished. quiz_answer (0-2), when given, records whether it was right; a wrong answer brings the lesson back after 3 days.
  /// Error codes: UNAUTHORIZED, VALIDATION_ERROR, PROFILE_NOT_FOUND, LESSON_NOT_FOUND.
  @POST('/api/v1/lessons/{lesson_id}/progress')
  Future<LessonToday> postLessonProgress({
    @Path('lesson_id') required String lessonId,
    @Body() required LessonProgress body,
    @Query('lang') Lang? lang = Lang.ar,
  });
}
