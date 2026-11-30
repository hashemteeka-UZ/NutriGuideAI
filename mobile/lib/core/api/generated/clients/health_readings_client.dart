// coverage:ignore-file
// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, unused_import, invalid_annotation_target, unnecessary_import

import 'package:dio/dio.dart';
import 'package:retrofit/retrofit.dart';

import '../models/health_reading_create.dart';
import '../models/health_reading_out.dart';
import '../models/health_reading_update.dart';
import '../models/kind.dart';
import '../models/reading_insights_out.dart';

part 'health_readings_client.g.dart';

@RestApi()
abstract class HealthReadingsClient {
  factory HealthReadingsClient(Dio dio, {String? baseUrl}) =
      _HealthReadingsClient;

  /// List Health Readings.
  ///
  /// Active readings whose local date is in from..to (at most 92 days), oldest first, optionally one kind. category follows AHA 2017 for blood pressure (BP_NORMAL, BP_ELEVATED, BP_STAGE_1, BP_STAGE_2, BP_CRISIS above 180 and/or 120) and ADA targets for glucose (fasting or before a meal 80-130 mg/dL, after a meal or random below 180, GLUCOSE_LOW below 70). urgent is true for a crisis, glucose below 54 or above 250; the app then shows its safety screen. .
  /// Error codes: UNAUTHORIZED, PROFILE_NOT_FOUND, VALIDATION_ERROR.
  @GET('/api/v1/health-readings')
  Future<List<HealthReadingOut>> listHealthReadings({
    @Query('from') required DateTime from,
    @Query('to') required DateTime to,
    @Query('kind') Kind? kind,
  });

  /// Create Health Reading.
  ///
  /// Store one reading. measured_at and updated_at may be at most 5 minutes after the server clock (CLOCK_SKEW). 201 when created; 200 when this client_uuid is already stored with the same content or a newer updated_at (DUPLICATE), or when a HEALTH_CONNECT record with the same external_id is replaced by a newer one (UPDATED). category follows AHA 2017 for blood pressure (BP_NORMAL, BP_ELEVATED, BP_STAGE_1, BP_STAGE_2, BP_CRISIS above 180 and/or 120) and ADA targets for glucose (fasting or before a meal 80-130 mg/dL, after a meal or random below 180, GLUCOSE_LOW below 70). urgent is true for a crisis, glucose below 54 or above 250; the app then shows its safety screen. .
  /// Error codes: UNAUTHORIZED, CLIENT_UUID_CONFLICT, CLOCK_SKEW, VALIDATION_ERROR.
  @POST('/api/v1/health-readings')
  Future<HealthReadingOut> createHealthReading({
    @Body() required HealthReadingCreate body,
  });

  /// Get Health Reading Insights.
  ///
  /// Observations over the last `days` local days, never a diagnosis. blood_pressure: mean morning (04:00-12:00 local) systolic on days after a logged day whose sodium was over the user's limit versus within it. glucose: mean after-meal glucose by tercile of the carbohydrate logged 1-3 hours before the reading. A part is null while any group has fewer than 4 values; days with a log of unknown sodium or carbohydrate are skipped.
  /// Error codes: UNAUTHORIZED, PROFILE_NOT_FOUND, VALIDATION_ERROR.
  @GET('/api/v1/health-readings/insights')
  Future<ReadingInsightsOut> getHealthReadingInsights({
    @Query('days') int? days = 30,
  });

  /// Delete Health Reading.
  ///
  /// Tombstone the reading. Deleting it again is accepted.
  /// Error codes: UNAUTHORIZED, READING_NOT_FOUND.
  @DELETE('/api/v1/health-readings/{client_uuid}')
  Future<void> deleteHealthReading({
    @Path('client_uuid') required String clientUuid,
  });

  /// Update Health Reading.
  ///
  /// Replace the values of a reading (last write wins on updated_at). An updated_at that is not newer than the stored one returns the stored reading with status STALE_IGNORED. kind, source and external_id cannot change (VALIDATION_ERROR).
  /// Error codes: UNAUTHORIZED, READING_NOT_FOUND, CLOCK_SKEW, VALIDATION_ERROR.
  @PUT('/api/v1/health-readings/{client_uuid}')
  Future<HealthReadingOut> updateHealthReading({
    @Path('client_uuid') required String clientUuid,
    @Body() required HealthReadingUpdate body,
  });
}
