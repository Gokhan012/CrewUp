import '../../../core/widgets/message_scaffold.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_radii.dart';
import '../../../app/theme/app_text_styles.dart';
import '../../../core/motion.dart';
import '../../../core/widgets/confirm_dialog.dart';
import '../../../app/theme/app_spacing.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/loading_scaffold.dart';
import '../../../core/widgets/gradient_button.dart';
import '../../auth/presentation/auth_providers.dart';
import '../../events/domain/event.dart';
import '../../events/domain/event_member.dart';
import '../../events/presentation/events_providers.dart';
import '../../events/presentation/events_strings.dart';
import '../../events/presentation/widgets/event_widgets.dart';
import '../domain/task.dart';
import '../domain/task_templates.dart';
import '../domain/task_warnings.dart';
import 'task_sheets.dart';
import 'task_styles.dart';
import 'tasks_providers.dart';
import 'tasks_strings.dart';

class TasksScreen extends ConsumerWidget {
  const TasksScreen({super.key, required this.eventId});

  final String eventId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final userId = ref.watch(currentUserProvider.select((user) => user?.id));
    final event = ref.watch(eventProvider(eventId));
    final members = ref.watch(eventMembersProvider(eventId));
    final tasks = ref.watch(tasksProvider(eventId));
    final all = [event, members, tasks];

    if (all.any((v) => v.hasError)) {
      return MessageScaffold(
        title: TasksStrings.title,
        icon: Icons.error_outline_rounded,
        message: EventsStrings.loadError,
        onRetry: () {
          ref.invalidate(eventProvider(eventId));
          ref.invalidate(eventMembersProvider(eventId));
          ref.invalidate(tasksProvider(eventId));
        },
      );
    }
    if (all.any((v) => !v.hasValue)) {
      return const LoadingScaffold(title: TasksStrings.title);
    }
    final me = members.requireValue.where((m) => m.userId == userId);
    // Like RLS: only members see the tasks.
    if (event.requireValue == null || me.isEmpty) {
      return const MessageScaffold(
        title: TasksStrings.title,
        icon: Icons.event_busy_outlined,
        heading: EventsStrings.notFound,
        message: EventsStrings.notFoundBody,
      );
    }
    return _TasksBody(
      event: event.requireValue!,
      me: me.single,
      tasks: tasks.requireValue,
    );
  }
}

enum _Filter { all, mine, open }

class _TasksBody extends ConsumerStatefulWidget {
  const _TasksBody({
    required this.event,
    required this.me,
    required this.tasks,
  });

  final Event event;
  final EventMember me;
  final List<Task> tasks;

  @override
  ConsumerState<_TasksBody> createState() => _TasksBodyState();
}

class _TasksBodyState extends ConsumerState<_TasksBody> {
  _Filter _filter = _Filter.all;

  /// One task action at a time; prevents double taps.
  bool _busy = false;

  String get _userId => widget.me.userId;
  bool get _isOwner => widget.event.isOwnedBy(_userId);

  /// A member who answered "Katılmıyorum" only manages their own tasks.
  bool get _readOnly => !_isOwner && widget.me.rsvp == Rsvp.no;

  EventTemplate? get _template =>
      _isOwner ? templateFor(widget.event.category) : null;

  static String _label(_Filter filter) => switch (filter) {
    _Filter.all => TasksStrings.filterAll,
    _Filter.mine => TasksStrings.filterMine,
    _Filter.open => TasksStrings.filterOpen,
  };

  bool _matches(Task task) => switch (_filter) {
    _Filter.all => true,
    _Filter.mine => task.assigneeId == _userId,
    _Filter.open => !task.isClaimed,
  };

  Future<void> _run(Future<void> Function() action) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await action();
    } catch (error) {
      if (mounted) showTaskError(context, error);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _openTemplate() => showTemplateSheet(
    context,
    eventId: widget.event.id,
    template: _template!,
    existing: widget.tasks,
  );

  void _openForm([Task? task]) => showTaskFormSheet(
    context,
    eventId: widget.event.id,
    existing: widget.tasks,
    task: task,
  );

  Future<void> _delete(Task task) async {
    final ok = await showConfirmDialog(
      context,
      title: TasksStrings.deleteTitle,
      body: TasksStrings.deleteBody(task.title),
      action: TasksStrings.delete,
      cancel: TasksStrings.cancel,
    );
    if (ok != true || !mounted) return;
    await _run(
      () =>
          ref.read(taskRepositoryProvider).deleteTask(task.id, userId: _userId),
    );
  }

  /// Narrow screen or large text: the app bar has no room for a labeled
  /// action next to the title.
  static bool _compactBar(BuildContext context) =>
      MediaQuery.sizeOf(context).width /
          MediaQuery.textScalerOf(context).scale(1) <
      340;

  @override
  Widget build(BuildContext context) {
    final tasks = widget.tasks;
    final repo = ref.read(taskRepositoryProvider);
    final warnings = taskWarnings(tasks);

    return Scaffold(
      appBar: AppBar(
        title: const Text(TasksStrings.title),
        actions: [
          if (_template != null)
            if (_compactBar(context))
              IconButton(
                tooltip: TasksStrings.fromTemplate,
                onPressed: _openTemplate,
                icon: const Icon(Icons.playlist_add_rounded),
              )
            else
              TextButton.icon(
                onPressed: _openTemplate,
                icon: const Icon(Icons.playlist_add_rounded),
                label: const Text(
                  TasksStrings.fromTemplate,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
          const SizedBox(width: 8),
        ],
      ),
      floatingActionButton: _readOnly
          ? null
          : FloatingActionButton.extended(
              onPressed: _openForm,
              backgroundColor: AppColors.accent,
              foregroundColor: Colors.white,
              shape: const StadiumBorder(),
              icon: const Icon(Icons.add_rounded),
              label: const Text(TasksStrings.addTask),
            ),
      // Not a ListView: lists are short and every row stays built.
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 96),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (warnings.isNotEmpty) ...[
              _WarningsPanel(warnings: warnings),
              const SizedBox(height: AppSpacing.md),
            ],
            if (tasks.isEmpty)
              EmptyState(
                icon: Icons.checklist_rounded,
                message: _template != null
                    ? TasksStrings.emptyTemplate
                    : TasksStrings.empty,
                actions: [
                  if (_template != null)
                    GradientButton(
                      label: TasksStrings.addTemplateTasks,
                      showArrow: false,
                      onPressed: _openTemplate,
                    ),
                ],
              )
            else ...[
              Wrap(
                spacing: 8,
                children: [
                  for (final filter in _Filter.values)
                    ChoiceChip(
                      label: Text(_label(filter)),
                      selected: _filter == filter,
                      showCheckmark: false,
                      onSelected: (_) => setState(() => _filter = filter),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              if (!tasks.any(_matches))
                const EmptyState(
                  icon: Icons.filter_alt_off_outlined,
                  message: TasksStrings.emptyFilter,
                ),
              for (final category in TaskCategory.values)
                if (tasks.any((t) => t.category == category && _matches(t)))
                  _Group(
                    category: category,
                    all: tasks.where((t) => t.category == category).toList(),
                    shown: tasks
                        .where((t) => t.category == category && _matches(t))
                        .toList(),
                    rowBuilder: (task) => _TaskRow(
                      key: ValueKey(task.id),
                      task: task,
                      userId: _userId,
                      canClaim: !_readOnly && !task.isClaimed,
                      canMarkDone:
                          task.isClaimed &&
                          (task.assigneeId == _userId || _isOwner),
                      canEdit: task.createdBy == _userId || _isOwner,
                      enabled: !_busy,
                      onClaim: () =>
                          _run(() => repo.claimTask(task.id, userId: _userId)),
                      onRelease: () => _run(
                        () => repo.releaseTask(task.id, userId: _userId),
                      ),
                      onDone: (done) => _run(
                        () => repo.setDone(task.id, done, userId: _userId),
                      ),
                      onEdit: () => _openForm(task),
                      onDelete: () => _delete(task),
                    ),
                  ),
            ],
          ],
        ),
      ),
    );
  }
}

/// All task warnings in one light panel: the first [shownCollapsed] lines,
/// the rest behind "N uyarı daha", so many warnings don't push the list
/// off the screen.
class _WarningsPanel extends StatefulWidget {
  const _WarningsPanel({required this.warnings});

  static const shownCollapsed = 2;

  final List<TaskWarning> warnings;

  @override
  State<_WarningsPanel> createState() => _WarningsPanelState();
}

class _WarningsPanelState extends State<_WarningsPanel> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final warnings = widget.warnings;
    final hidden = warnings.length - _WarningsPanel.shownCollapsed;
    final shown = _expanded || hidden <= 0
        ? warnings
        : warnings.take(_WarningsPanel.shownCollapsed).toList();
    return Container(
      key: const Key('task-warnings'),
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 4),
      decoration: BoxDecoration(
        color: AppColors.tileOrange.withValues(alpha: 0.12),
        borderRadius: AppRadii.tileRadius,
        border: Border.all(color: AppColors.tileOrange.withValues(alpha: 0.5)),
      ),
      child: AnimatedSize(
        duration: Motion.duration(context, Motion.medium),
        curve: Motion.enter,
        alignment: Alignment.topCenter,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final warning in shown)
              Padding(
                padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                child: _WarningLine(warning: warning),
              ),
            if (hidden > 0)
              TextButton(
                onPressed: () => setState(() => _expanded = !_expanded),
                style: TextButton.styleFrom(
                  foregroundColor: AppColors.textPrimary,
                  visualDensity: VisualDensity.compact,
                  padding: EdgeInsets.zero,
                ),
                child: Text(
                  _expanded
                      ? TasksStrings.fewerWarnings
                      : TasksStrings.moreWarnings(hidden),
                ),
              )
            else
              const SizedBox(height: AppSpacing.xs),
          ],
        ),
      ),
    );
  }
}

class _WarningLine extends ConsumerWidget {
  const _WarningLine({required this.warning});

  final TaskWarning warning;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final text = switch (warning) {
      UnclaimedCategory(:final category) => TasksStrings.unclaimed(category),
      DuplicateItem(:final title, :final assigneeIds) => TasksStrings.duplicate(
        title,
        [
          for (final id in assigneeIds)
            ref.watch(profileProvider(id)).value?.firstName ?? '',
        ],
      ),
    };
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Icon(Icons.info_outline_rounded, color: AppColors.tileOrange),
        const SizedBox(width: 10),
        Expanded(child: Text(text, style: AppTextStyles.body)),
      ],
    );
  }
}

class _Group extends StatelessWidget {
  const _Group({
    required this.category,
    required this.all,
    required this.shown,
    required this.rowBuilder,
  });

  final TaskCategory category;
  final List<Task> all;
  final List<Task> shown;
  final Widget Function(Task task) rowBuilder;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.only(left: 4, bottom: 8),
            child: Row(
              children: [
                Icon(category.icon, color: AppColors.accent, size: 22),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    TasksStrings.category(category),
                    style: AppTextStyles.title,
                  ),
                ),
                Text(
                  '${all.where((t) => t.isClaimed).length}/${all.length}',
                  style: AppTextStyles.label.copyWith(
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          Container(
            decoration: BoxDecoration(
              color: AppColors.card,
              borderRadius: AppRadii.cardRadius,
              boxShadow: AppShadows.soft,
            ),
            child: Column(
              children: [
                for (final (i, task) in shown.indexed) ...[
                  if (i > 0)
                    const Divider(height: 1, indent: 16, endIndent: 16),
                  rowBuilder(task),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _TaskRow extends ConsumerWidget {
  const _TaskRow({
    super.key,
    required this.task,
    required this.userId,
    required this.canClaim,
    required this.canMarkDone,
    required this.canEdit,
    required this.enabled,
    required this.onClaim,
    required this.onRelease,
    required this.onDone,
    required this.onEdit,
    required this.onDelete,
  });

  final Task task;
  final String userId;
  final bool canClaim;
  final bool canMarkDone;
  final bool canEdit;
  final bool enabled;
  final VoidCallback onClaim;
  final VoidCallback onRelease;
  final ValueChanged<bool> onDone;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final assignee = task.assigneeId;
    final assigneeName = assignee == null
        ? null
        : ref.watch(profileProvider(assignee)).value?.firstName ?? '';

    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 6, 4, 6),
      child: Row(
        children: [
          if (canMarkDone)
            Checkbox(
              value: task.done,
              onChanged: enabled ? (v) => onDone(v ?? false) : null,
              semanticLabel: TasksStrings.markDone,
            )
          else
            SizedBox(
              width: 48,
              child: AnimatedSwitcher(
                duration: Motion.duration(context, Motion.medium),
                transitionBuilder: (child, animation) =>
                    ScaleTransition(scale: animation, child: child),
                child: task.done
                    ? const Icon(
                        Icons.check_circle_rounded,
                        key: ValueKey('done'),
                        color: AppColors.tileGreen,
                      )
                    : const SizedBox.shrink(key: ValueKey('open')),
              ),
            ),
          Expanded(
            // The assignee line grows in / out when claimed or released.
            child: AnimatedSize(
              duration: Motion.duration(context, Motion.medium),
              curve: Motion.enter,
              alignment: Alignment.topLeft,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    task.title,
                    style: AppTextStyles.body.copyWith(
                      fontWeight: FontWeight.w600,
                      decoration: task.done ? TextDecoration.lineThrough : null,
                      color: task.done
                          ? AppColors.textSecondary
                          : AppColors.textPrimary,
                    ),
                  ),
                  if (task.note != null)
                    Text(task.note!, style: AppTextStyles.bodySecondary),
                  if (assignee != null) ...[
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        MemberAvatar(assignee, size: 22),
                        const SizedBox(width: 6),
                        Flexible(
                          child: Text(
                            assigneeName!,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTextStyles.label,
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ),
          if (canClaim)
            FilledButton(
              onPressed: enabled ? onClaim : null,
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.accent,
                shape: const StadiumBorder(),
                visualDensity: VisualDensity.compact,
              ),
              child: const Text(TasksStrings.claim),
            ),
          if (assignee == userId && !task.done)
            TextButton(
              onPressed: enabled ? onRelease : null,
              child: const Text(TasksStrings.release),
            ),
          if (canEdit)
            PopupMenuButton<String>(
              tooltip: TasksStrings.menu,
              icon: const Icon(Icons.more_vert_rounded),
              onSelected: (value) => value == 'edit' ? onEdit() : onDelete(),
              itemBuilder: (_) => const [
                PopupMenuItem(value: 'edit', child: Text(TasksStrings.edit)),
                PopupMenuItem(
                  value: 'delete',
                  child: Text(TasksStrings.delete),
                ),
              ],
            )
          else
            const SizedBox(width: 8),
        ],
      ),
    );
  }
}
