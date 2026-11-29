import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/widgets/app_card.dart';
import '../../../app/routes.dart';
import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_radii.dart';
import '../../../app/theme/app_text_styles.dart';
import '../domain/task_warnings.dart';
import 'tasks_providers.dart';
import 'tasks_strings.dart';

/// "Görevler" card on the event detail; opens the tasks screen.
class TasksSummaryCard extends ConsumerWidget {
  const TasksSummaryCard({super.key, required this.eventId});

  final String eventId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tasks = ref.watch(tasksProvider(eventId)).value ?? const [];
    final warnings = taskWarnings(tasks).length;

    return AppCard(
      onTap: () => context.push(AppRoutes.eventTasks(eventId)),
      padding: const EdgeInsets.all(16),
      child: Row(
        children: [
          const Icon(
            Icons.checklist_rounded,
            size: 32,
            color: AppColors.accent,
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(TasksStrings.title, style: AppTextStyles.title),
                const SizedBox(height: 4),
                Text(
                  tasks.isEmpty
                      ? TasksStrings.noTasks
                      : TasksStrings.summary(
                          tasks.where((t) => t.isClaimed).length,
                          tasks.length,
                          tasks.where((t) => t.done).length,
                        ),
                  style: AppTextStyles.bodySecondary,
                ),
              ],
            ),
          ),
          if (warnings > 0)
            Container(
              margin: const EdgeInsets.only(left: 8),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: AppColors.tileOrange.withValues(alpha: 0.15),
                borderRadius: AppRadii.pillRadius,
              ),
              child: Text(
                TasksStrings.warningCount(warnings),
                style: AppTextStyles.label.copyWith(
                  color: AppColors.tileOrange,
                ),
              ),
            ),
          const Icon(Icons.chevron_right_rounded, color: AppColors.accent),
        ],
      ),
    );
  }
}
