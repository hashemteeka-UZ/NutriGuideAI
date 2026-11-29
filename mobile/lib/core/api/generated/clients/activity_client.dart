// coverage:ignore-file
// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, unused_import, invalid_annotation_target, unnecessary_import

import 'package:dio/dio.dart';
import 'package:retrofit/retrofit.dart';

import '../models/activity_out.dart';
import '../models/activity_put.dart';

part 'activity_client.g.dart';

@RestApi()
abstract class ActivityClient {
  factory ActivityClient(Dio dio, {String? baseUrl}) = _ActivityClient;

  /// Put Activity.
  ///
  /// Create or replace the Health Connect totals of that local date: steps, sleep minutes and resting heart rate. A null metric is unknown, not zero. STALE_IGNORED keeps the stored row when updated_at is older. Sending the same day again with a newer updated_at replaces it (idempotent for a repeated sync).
  /// Error codes: UNAUTHORIZED, CLOCK_SKEW, VALIDATION_ERROR.
  @PUT('/api/v1/daily-activity/{day}')
  Future<ActivityOut> putActivity({
    @Path('day') required DateTime day,
    @Body() required ActivityPut body,
  });
}
