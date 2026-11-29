/// Packaged products by barcode (API 1.3.0, `/products/{barcode}`).
library;

enum Nutrient { fat, saturates, sugars, salt }

enum LightLevel { low, medium, high, unknown }

LightLevel lightLevel(String? value) => switch (value) {
  'LOW' => LightLevel.low,
  'MEDIUM' => LightLevel.medium,
  'HIGH' => LightLevel.high,
  _ => LightLevel.unknown,
};

class ProductReason {
  const ProductReason({
    required this.nutrient,
    required this.level,
    required this.per100,
    required this.perPortion,
    this.perPortionAmount,
    this.condition,
  });

  final Nutrient nutrient;
  final LightLevel level;
  final double per100;

  /// True when the light is HIGH because of the portion (FSA 2016).
  final bool perPortion;
  final double? perPortionAmount;

  /// The condition code that makes it weigh more, such as HYPERTENSION.
  final String? condition;
}

/// Label values per 100 g (or 100 ml).
class Per100 {
  const Per100({
    required this.kcal,
    this.fatG,
    this.satFatG,
    this.sugarsG,
    this.saltG,
    this.carbsG,
    this.proteinG,
  });

  final double kcal;
  final double? fatG;
  final double? satFatG;
  final double? sugarsG;
  final double? saltG;
  final double? carbsG;
  final double? proteinG;
}

class Product {
  const Product({
    required this.barcode,
    required this.per100,
    required this.lights,
    required this.perPortionLights,
    required this.reasons,
    required this.allergenConflicts,
    required this.isDrink,
    this.name,
    this.brand,
    this.imageUrl,
    this.servingG,
    this.grade,
    this.gradeCappedBy,
  });

  final String barcode;
  final String? name;
  final String? brand;
  final String? imageUrl;
  final double? servingG;
  final bool isDrink;
  final Per100 per100;

  /// A to D; null when a light is unknown (INSUFFICIENT_DATA).
  final String? grade;

  /// Why a cap lowered the score letter; null when the score letter stood.
  final String? gradeCappedBy;
  final Map<Nutrient, LightLevel> lights;

  /// Lights that are HIGH because of the portion, not per 100.
  final Set<Nutrient> perPortionLights;
  final List<ProductReason> reasons;
  final List<String> allergenConflicts;

  String get title => name ?? barcode;
}

/// What one portion holds; null where the label has no value.
class PortionFacts {
  const PortionFacts({required this.kcal, this.sugarsG, this.saltG});

  final double kcal;
  final double? sugarsG;
  final double? saltG;
}

PortionFacts portionFacts(Per100 per100, double grams) {
  final share = grams / 100;
  return PortionFacts(
    kcal: per100.kcal * share,
    sugarsG: per100.sugarsG == null ? null : per100.sugarsG! * share,
    saltG: per100.saltG == null ? null : per100.saltG! * share,
  );
}

/// The server accepts 8 to 14 digits whose GTIN check digit is right.
bool validBarcode(String code) {
  if (!RegExp(r'^\d{8,14}$').hasMatch(code)) {
    return false;
  }
  var sum = 0;
  final body = code.substring(0, code.length - 1);
  for (var i = 0; i < body.length; i++) {
    final digit = body.codeUnitAt(body.length - 1 - i) - 48;
    sum += i.isEven ? digit * 3 : digit;
  }
  final check = (10 - sum % 10) % 10;
  return check == code.codeUnitAt(code.length - 1) - 48;
}

/// Values the user typed from the nutrition table.
class LabelDraft {
  const LabelDraft({
    required this.kcal,
    this.name,
    this.fatG,
    this.satFatG,
    this.sugarsG,
    this.saltG,
    this.carbsG,
    this.proteinG,
    this.servingG,
    this.isDrink = false,
  });

  final String? name;
  final double kcal;
  final double? fatG;
  final double? satFatG;
  final double? sugarsG;
  final double? saltG;
  final double? carbsG;
  final double? proteinG;
  final double? servingG;
  final bool isDrink;

  /// Inside the API's ranges.
  bool get valid {
    bool grams(double? value) => value == null || (value >= 0 && value <= 100);
    if (kcal < 0 || kcal > 900) {
      return false;
    }
    final serving = servingG;
    if (serving != null && (serving <= 0 || serving > 2000)) {
      return false;
    }
    return grams(fatG) &&
        grams(satFatG) &&
        grams(sugarsG) &&
        grams(saltG) &&
        grams(carbsG) &&
        grams(proteinG);
  }
}

/// A scan kept on the phone (the last 20).
class ScanEntry {
  const ScanEntry({
    required this.barcode,
    required this.scannedAt,
    this.name,
    this.brand,
    this.grade,
  });

  final String barcode;
  final String? name;
  final String? brand;
  final String? grade;
  final DateTime scannedAt;
}

class ProductException implements Exception {
  const ProductException(this.code, {this.network = false});

  /// PRODUCT_NOT_FOUND, PRODUCT_LOOKUP_BUSY, NETWORK, VALIDATION_ERROR, ...
  final String code;
  final bool network;

  @override
  String toString() => 'ProductException($code)';
}
