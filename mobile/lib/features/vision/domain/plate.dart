/// Portion chips: small ×0.75, medium ×1, large ×1.25.
enum Portion { small, medium, large }

double portionFactor(Portion portion) {
  return switch (portion) {
    Portion.small => 0.75,
    Portion.medium => 1,
    Portion.large => 1.25,
  };
}

/// One visible component. Grams already include the portion factor.
class PlateItem {
  const PlateItem({
    required this.name,
    required this.grams,
    this.ingredientId,
    this.ingredientLabel,
  });

  final String name;
  final double grams;
  final int? ingredientId;
  final String? ingredientLabel;

  PlateItem copyWith({
    double? grams,
    int? ingredientId,
    String? ingredientLabel,
  }) {
    return PlateItem(
      name: name,
      grams: grams ?? this.grams,
      ingredientId: ingredientId ?? this.ingredientId,
      ingredientLabel: ingredientLabel ?? this.ingredientLabel,
    );
  }
}

/// Scales a plate total in proportion to the grams the user kept.
double scaledTotal(double? base, double originalGrams, double currentGrams) {
  if (base == null || originalGrams <= 0) {
    return 0;
  }
  return base * currentGrams / originalGrams;
}

double totalGrams(List<PlateItem> items) {
  var sum = 0.0;
  for (final item in items) {
    sum += item.grams;
  }
  return sum;
}
