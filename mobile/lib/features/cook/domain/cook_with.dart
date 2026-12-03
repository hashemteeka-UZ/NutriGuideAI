/// «ماذا أطبخ بما عندي» (v2). The server ranks the meals; the app only shows
/// them and offers to swap one into today's plan.
class CookIngredient {
  const CookIngredient({required this.id, required this.name});

  final int id;
  final String name;

  @override
  bool operator ==(Object other) => other is CookIngredient && other.id == id;

  @override
  int get hashCode => id.hashCode;
}

class CookMatch {
  const CookMatch({
    required this.mealId,
    required this.name,
    required this.kcal,
    required this.haveCount,
    required this.totalCount,
    required this.missing,
    required this.slots,
  });

  final int mealId;
  final String name;
  final double kcal;
  final int haveCount;
  final int totalCount;
  final List<String> missing;

  /// Slots the meal is allowed in for this user.
  final List<String> slots;
}

class CookWithResult {
  const CookWithResult({required this.matches, this.remainingKcal});

  final int? remainingKcal;
  final List<CookMatch> matches;
}

/// Searched when a common chip is tapped; the first result is added.
const commonCookQueriesAr = <String>[
  'بيض',
  'طماطم',
  'بصل',
  'أرز',
  'دجاج',
  'عدس',
  'خبز',
  'حليب',
];
const commonCookQueriesEn = <String>[
  'egg',
  'tomato',
  'onion',
  'rice',
  'chicken',
  'lentil',
  'bread',
  'milk',
];

/// The first unlogged item of the plan whose slot the meal is allowed in.
int? swapTarget(
  List<({int planItemId, String slot, bool logged})> items,
  List<String> slots,
) {
  for (final slot in slots) {
    for (final item in items) {
      if (item.slot == slot && !item.logged) {
        return item.planItemId;
      }
    }
  }
  return null;
}
