import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/routes.dart';
import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_spacing.dart';
import '../../../app/theme/app_text_styles.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/section_header.dart';
import '../../auth/presentation/auth_providers.dart';
import '../../events/presentation/events_providers.dart';
import '../../tasks/domain/task.dart';
import '../../tasks/presentation/task_sheets.dart';
import '../../tasks/presentation/task_styles.dart';
import '../../tasks/presentation/tasks_providers.dart';
import '../domain/my_tasks.dart';
import 'highlight_page.dart';
import 'highlights_providers.dart';
import 'highlights_strings.dart';

/// "Görevlerim": the tasks assigned to me in all my events, by event, with
/// done/open toggles.
class MyTasksScreen extends ConsumerStatefulWidget {
  const MyTasksScreen({super.key});

  @override
  ConsumerState<MyTasksScreen> createState() => _MyTasksScreenState();
}

class _MyTasksScreenState extends ConsumerState<MyTasksScreen> {
  /// Tasks with a toggle in flight; prevents double taps.
  final _busy = <String>{};

  Future<void> _toggle(Task task) async {
    final userId = ref.read(currentUserProvider)?.id;
    if (userId == null || !_busy.add(task.id)) return;
    setState(() {});
    try {
      await ref
          .read(taskRepositoryProvider)
          .setDone(task.id, !task.done, userId: userId);
    } catch (error) {
      if (mounted) showTaskError(context, error);
    } finally {
      _busy.remove(task.id);
      if (mounted) setState(() {});
    }
  }

  @override
  Widget build(BuildContext context) {
    return HighlightPage<List<EventTasks>>(
      title: HighlightsStrings.tasksTitle,
      value: ref.watch(myTasksProvider),
      onRetry: () {
        ref.invalidate(myEventsProvider);
        ref.invalidate(tasksProvider);
      },
      children: (groups) => [
        if (groups.isEmpty)
          const EmptyState(
            icon: Icons.checklist_rounded,
            message: HighlightsStrings.noTasks,
          ),
        for (final group in groups) ...[
          SectionHeader(
            title: group.event.title,
            count: HighlightsStrings.openTasks(
              group.openCount,
              group.tasks.length,
            ),
          ),
          AppCard(
            key: ValueKey('my-tasks-${group.event.id}'),
            padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
            // The list tiles' ink draws on this, above the card color.
            child: Material(
              type: MaterialType.transparency,
              child: Column(
                children: [
                  for (final task in group.tasks)
                    CheckboxListTile(
                      key: ValueKey('my-task-${task.id}'),
                      value: task.done,
                      onChanged: _busy.contains(task.id)
                          ? null
                          : (_) => _toggle(task),
                      controlAffinity: ListTileControlAffinity.leading,
                      secondary: Icon(
                        task.category.icon,
                        color: AppColors.accent,
                      ),
                      title: Text(
                        task.title,
                        style: AppTextStyles.body.copyWith(
                          decoration: task.done
                              ? TextDecoration.lineThrough
                              : null,
                          color: task.done
                              ? AppColors.textSecondary
                              : AppColors.textPrimary,
                        ),
                      ),
                      checkboxSemanticLabel: task.done
                          ? HighlightsStrings.markOpen
                          : HighlightsStrings.markDone,
                    ),
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton.icon(
                      onPressed: () =>
                          context.push(AppRoutes.eventTasks(group.event.id)),
                      icon: const Icon(Icons.chevron_right_rounded),
                      label: const Text(HighlightsStrings.openEventTasks),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.xl),
        ],
      ],
    );
  }
}
