import 'package:intl/intl.dart';

import '../../../core/l10n/app_localizations.dart';
import '../domain/lesson.dart';

String lessonTaskText(AppLocalizations l10n, LessonTask task) {
  return switch (task.type) {
    LessonTaskType.logReadingMorning => l10n.lessonTaskReadingMorning,
    LessonTaskType.sodiumUnder => l10n.lessonTaskSodium(
      // Isolated so «2,000» keeps its digits in Arabic text.
      '${String.fromCharCode(0x2066)}'
      '${NumberFormat.decimalPattern('en').format(task.maxMg ?? 2000)}'
      '${String.fromCharCode(0x2069)}',
    ),
    LessonTaskType.logAllMeals => l10n.lessonTaskAllMeals,
    LessonTaskType.waterGoal => l10n.lessonTaskWater,
    LessonTaskType.postMealGlucose => l10n.lessonTaskPostMeal,
    LessonTaskType.unknown => l10n.lessonTaskOther,
  };
}
