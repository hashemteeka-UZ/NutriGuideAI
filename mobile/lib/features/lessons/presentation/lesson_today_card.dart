import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/l10n/app_localizations.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/ui/emoji.dart';
import '../../../core/ui/kit.dart';
import '../data/lessons_api.dart';
import 'lesson_format.dart';

/// «مهمة اليوم» on Today: the lesson of the day and its task, which turns
/// into a success mark once the server finds it done in the user's data.
class LessonTodayCard extends ConsumerWidget {
  const LessonTodayCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final today = ref.watch(lessonTodayProvider).asData?.value;
    final lesson = today?.lesson;
    if (lesson == null) {
      return const SizedBox.shrink();
    }
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    final done = lesson.task.done;
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: AppCard(
        key: const Key('lesson-today'),
        tint: done ? colors.brand : null,
        onTap: () => context.push('/lesson'),
        child: Row(
          children: <Widget>[
            Emoji(
              done ? 'check-mark-button' : lesson.cards.first.icon,
              size: 36,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    l10n.lessonTodayTitle,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: colors.fg3,
                    ),
                  ),
                  Text(
                    lesson.title,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    done
                        ? l10n.lessonTaskDone
                        : lessonTaskText(l10n, lesson.task),
                    key: const Key('lesson-today-task'),
                    style: TextStyle(color: done ? colors.brand2 : colors.fg2),
                  ),
                ],
              ),
            ),
            Icon(
              done ? Icons.check_circle_rounded : Icons.chevron_right_rounded,
              color: done ? colors.brand : colors.fg3,
              textDirection: Directionality.of(context),
            ),
          ],
        ),
      ),
    );
  }
}
