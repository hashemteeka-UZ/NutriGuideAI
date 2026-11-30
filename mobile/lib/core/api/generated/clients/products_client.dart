// coverage:ignore-file
// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, unused_import, invalid_annotation_target, unnecessary_import

import 'package:dio/dio.dart';
import 'package:retrofit/retrofit.dart';

import '../models/product_label.dart';
import '../models/product_out.dart';

part 'products_client.g.dart';

@RestApi()
abstract class ProductsClient {
  factory ProductsClient(Dio dio, {String? baseUrl}) = _ProductsClient;

  /// Get Product.
  ///
  /// A packaged product by EAN/UPC barcode (8 to 14 digits with a valid check digit). The user's own label scan wins; otherwise the cached Open Food Facts product, refreshed after 30 days (a stale copy is served when Open Food Facts fails). Nutrition is the label's per 100 g; salt = sodium x 2.5 when only one is given. PRODUCT_NOT_FOUND when Open Food Facts has no product or no usable nutrition: scan the label instead. PRODUCT_LOOKUP_BUSY when this server's share of the Open Food Facts limit (15 per minute) is used up. evaluation uses the UK FSA front-of-pack thresholds (2016) for fat, saturates, sugars and salt (LOW 0, MEDIUM 1, HIGH 2 points): criteria is DRINK for Open Food Facts beverages or a label marked is_drink, else FOOD; a light is HIGH per portion (light_basis PER_PORTION) when a serving over 100 g (150 ml for drinks) passes the portion limit. Salt weighs x2 for hypertension, sugars x2 for type 2 diabetes, saturates x2 and salt x1.5 for heart disease (the largest weight wins). grade is A below 0.2 of the possible points, B below 0.4, C below 0.6, else D, and only when all four values are known; otherwise grade is null and grade_reason INSUFFICIENT_DATA. The letter is then capped so it is never better than the worst relevant light: any HIGH light caps at C (grade_capped_by HIGH_LIGHT), a HIGH light on a nutrient weighted for a condition caps at D (HIGH_CONDITION_NUTRIENT), a MEDIUM light on a weighted nutrient caps at B (MEDIUM_CONDITION_NUTRIENT), and a drink with sugars MEDIUM caps at B for every user (DRINK_SUGARS_MEDIUM; WHO 2015 counts fruit-juice sugars as free sugars). The reason names the cap that actually lowered the letter. reasons are the top 3 by weighted points; allergen_conflicts are the user's avoided allergens on the label. .
  /// Error codes: UNAUTHORIZED, VALIDATION_ERROR, PRODUCT_NOT_FOUND, PRODUCT_LOOKUP_BUSY, PRODUCT_LOOKUP_UNAVAILABLE.
  @GET('/api/v1/products/{barcode}')
  Future<ProductOut> getProduct({
    @Path('barcode') required String barcode,
  });

  /// Save Product Label.
  ///
  /// Store the label values the user confirmed (read on the phone), for this user only. Sending it again replaces them. energy_kcal is required. evaluation uses the UK FSA front-of-pack thresholds (2016) for fat, saturates, sugars and salt (LOW 0, MEDIUM 1, HIGH 2 points): criteria is DRINK for Open Food Facts beverages or a label marked is_drink, else FOOD; a light is HIGH per portion (light_basis PER_PORTION) when a serving over 100 g (150 ml for drinks) passes the portion limit. Salt weighs x2 for hypertension, sugars x2 for type 2 diabetes, saturates x2 and salt x1.5 for heart disease (the largest weight wins). grade is A below 0.2 of the possible points, B below 0.4, C below 0.6, else D, and only when all four values are known; otherwise grade is null and grade_reason INSUFFICIENT_DATA. The letter is then capped so it is never better than the worst relevant light: any HIGH light caps at C (grade_capped_by HIGH_LIGHT), a HIGH light on a nutrient weighted for a condition caps at D (HIGH_CONDITION_NUTRIENT), a MEDIUM light on a weighted nutrient caps at B (MEDIUM_CONDITION_NUTRIENT), and a drink with sugars MEDIUM caps at B for every user (DRINK_SUGARS_MEDIUM; WHO 2015 counts fruit-juice sugars as free sugars). The reason names the cap that actually lowered the letter. reasons are the top 3 by weighted points; allergen_conflicts are the user's avoided allergens on the label. .
  /// Error codes: UNAUTHORIZED, VALIDATION_ERROR.
  @POST('/api/v1/products/{barcode}/label')
  Future<ProductOut> saveProductLabel({
    @Path('barcode') required String barcode,
    @Body() required ProductLabel body,
  });
}
