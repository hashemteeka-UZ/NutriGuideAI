// coverage:ignore-file
// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, unused_import, invalid_annotation_target, unnecessary_import

import 'package:dio/dio.dart';
import 'package:retrofit/retrofit.dart';

import '../models/adaptive_suggestion_view.dart';
import '../models/profile_state.dart';
import '../models/profile_update.dart';
import '../models/ramadan_mode.dart';
import '../models/target.dart';
import '../models/targets_view.dart';

part 'profile_client.g.dart';

@RestApi()
abstract class ProfileClient {
  factory ProfileClient(Dio dio, {String? baseUrl}) = _ProfileClient;

  /// Get Profile.
  ///
  /// The saved profile, screening, and the current target when one exists.
  /// Error codes: UNAUTHORIZED, PROFILE_NOT_FOUND.
  @GET('/api/v1/me/profile')
  Future<ProfileState> getProfile();

  /// Update Profile.
  ///
  /// Replace the profile. The first save requires current_weight_kg; a later value is stored as today's weight. At most one target is created per save. An ineligible screening is returned in the body, not as an error, and closes the current target.
  /// Error codes: UNAUTHORIZED, VALIDATION_ERROR, UNKNOWN_CODE, NO_WEIGHT, TARGET_VALIDATION, INVALID_TIMEZONE.
  @PUT('/api/v1/me/profile')
  Future<ProfileState> updateProfile({
    @Body() required ProfileUpdate body,
  });

  /// Put Ramadan Mode.
  ///
  /// Turn Ramadan meal timing on or off. When on, plans generated afterwards have suhoor (40 % of the day's energy, stored as BREAKFAST), iftar (45 %, stored as DINNER) and at most one snack (15 %). The day's target and every nutrient limit stay the same; existing plans are not changed.
  /// Error codes: UNAUTHORIZED, PROFILE_NOT_FOUND.
  @PUT('/api/v1/me/ramadan-mode')
  Future<RamadanMode> putRamadanMode({
    @Body() required RamadanMode body,
  });

  /// Get Targets.
  ///
  /// Screening, the current calorie target, and the water goal including reminders_default_off.
  /// Error codes: UNAUTHORIZED, PROFILE_NOT_FOUND.
  @GET('/api/v1/me/targets')
  Future<TargetsView> getTargets();

  /// Get Adaptive Suggestion.
  ///
  /// Estimated maintenance energy from the last 28 days (logged intake and weights) and, when it differs from the current TDEE by more than 100 kcal, a change of at most 150 kcal. Nothing is changed by this call.
  /// Error codes: UNAUTHORIZED, PROFILE_NOT_FOUND, NO_TARGET, NOT_ELIGIBLE.
  @GET('/api/v1/me/targets/adaptive-suggestion')
  Future<AdaptiveSuggestionView> getAdaptiveSuggestion();

  /// Accept Adaptive Suggestion.
  ///
  /// Apply the current suggestion, recomputed on the server, as a new target with reason ADAPTIVE. NO_ADAPTIVE_SUGGESTION when the status is not SUGGEST.
  /// Error codes: UNAUTHORIZED, PROFILE_NOT_FOUND, NO_TARGET, NOT_ELIGIBLE, NO_WEIGHT, NO_ADAPTIVE_SUGGESTION.
  @POST('/api/v1/me/targets/adaptive-suggestion/accept')
  Future<Target> acceptAdaptiveSuggestion();
}
