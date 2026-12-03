/// Daily lessons (v2): what the app shows. The server picks the lesson and
/// checks the task from the user's own logs and readings.
enum LessonTaskType {
  logReadingMorning,
  sodiumUnder,
  logAllMeals,
  waterGoal,
  postMealGlucose,
  unknown,
}

class LessonCard {
  const LessonCard({required this.text, required this.icon});

  final String text;
  final String icon;
}

class LessonQuiz {
  const LessonQuiz({
    required this.question,
    required this.options,
    required this.correct,
    required this.explain,
  });

  final String question;
  final List<String> options;
  final int correct;
  final String explain;
}

class LessonTask {
  const LessonTask({required this.type, required this.done, this.maxMg});

  final LessonTaskType type;
  final int? maxMg;
  final bool done;
}

class Lesson {
  const Lesson({
    required this.id,
    required this.track,
    required this.title,
    required this.cards,
    required this.takeaway,
    required this.quiz,
    required this.task,
    required this.sourceName,
    required this.sourceUrl,
    required this.completed,
    this.quizCorrect,
  });

  final String id;
  final String track;
  final String title;
  final List<LessonCard> cards;
  final String takeaway;
  final LessonQuiz quiz;
  final LessonTask task;
  final String sourceName;
  final String sourceUrl;
  final bool completed;
  final bool? quizCorrect;
}

class LessonToday {
  const LessonToday({required this.reason, this.lesson});

  /// TODAY, TRIGGER, REVIEW, NEXT or ALL_DONE.
  final String reason;
  final Lesson? lesson;
}

/// Pages of the stories view: the cards, the takeaway, the quiz, the task.
int lessonPageCount(Lesson lesson) => lesson.cards.length + 3;
