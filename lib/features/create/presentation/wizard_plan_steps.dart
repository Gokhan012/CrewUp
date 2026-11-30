import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_spacing.dart';
import '../../../app/theme/app_text_styles.dart';
import '../../../core/capabilities.dart';
import '../../../core/clock.dart';
import '../../../core/formatters.dart';
import '../../../core/money.dart';
import '../../../core/turkish_text.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/app_sheet.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/gradient_button.dart';
import '../../../core/widgets/skeleton.dart';
import '../../../core/widgets/user_avatar.dart';
import '../../events/presentation/events_strings.dart';
import '../../events/presentation/widgets/event_widgets.dart';
import '../../friends/presentation/friend_group_sheets.dart';
import '../../friends/presentation/friends_providers.dart';
import '../../tasks/domain/task.dart';
import '../../tasks/presentation/task_styles.dart';
import '../../tasks/presentation/tasks_strings.dart';
import '../domain/create_wizard.dart';
import 'create_strings.dart';
import 'create_wizard_controller.dart';
import 'wizard_widgets.dart';

/// Step 4 "Katılımcılar": the invite code, friends to invite (fake mode
/// with the friends flag) and the expected head count.
class PeopleStep extends ConsumerStatefulWidget {
  const PeopleStep({super.key, required this.showErrors});

  final bool showErrors;

  @override
  ConsumerState<PeopleStep> createState() => _PeopleStepState();
}

class _PeopleStepState extends ConsumerState<PeopleStep> {
  final _search = TextEditingController();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final draft = ref.watch(createWizardProvider) ?? WizardDraft.scratch;
    final controller = ref.read(createWizardProvider.notifier);
    final showFriends = ref.watch(capabilitiesProvider).friends;
    final issues = widget.showErrors
        ? draft.issues(WizardStep.people, now: ref.read(clockProvider)())
        : const <WizardIssue>[];
    return WizardStepBody(
      step: WizardStep.people,
      children: [
        const InfoBox(
          icon: Icons.vpn_key_outlined,
          title: CreateStrings.inviteCodeTitle,
          text: CreateStrings.inviteCodeBody,
        ),
        if (showFriends) ...[
          FieldLabel(
            CreateStrings.friendsTitle,
            trailing: draft.inviteIds.isEmpty
                ? null
                : Text(
                    CreateStrings.chosenCount(draft.inviteIds.length),
                    style: AppTextStyles.bodySecondary,
                  ),
          ),
          const Padding(
            padding: EdgeInsets.fromLTRB(
              AppSpacing.xs,
              0,
              AppSpacing.xs,
              AppSpacing.sm,
            ),
            child: Text(
              CreateStrings.friendsBody,
              style: AppTextStyles.bodySecondary,
            ),
          ),
          _FriendPicker(search: _search, chosen: draft.inviteIds),
        ],
        const FieldLabel(CreateStrings.expectedTitle),
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  IconButton.filledTonal(
                    key: const ValueKey('wizard-fewer'),
                    tooltip: CreateStrings.fewer,
                    onPressed:
                        draft.expectedParticipants > WizardDraft.minParticipants
                        ? () => controller.update(
                            (d) =>
                                d.withParticipants(d.expectedParticipants - 1),
                          )
                        : null,
                    icon: const Icon(Icons.remove_rounded),
                  ),
                  Expanded(
                    child: Text(
                      CreateStrings.people(draft.expectedParticipants),
                      key: const ValueKey('wizard-expected'),
                      textAlign: TextAlign.center,
                      style: AppTextStyles.title,
                    ),
                  ),
                  IconButton.filledTonal(
                    key: const ValueKey('wizard-more'),
                    tooltip: CreateStrings.more,
                    onPressed:
                        draft.expectedParticipants < WizardDraft.maxParticipants
                        ? () => controller.update(
                            (d) =>
                                d.withParticipants(d.expectedParticipants + 1),
                          )
                        : null,
                    icon: const Icon(Icons.add_rounded),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.sm),
              const Text(
                CreateStrings.expectedBody,
                style: AppTextStyles.bodySecondary,
              ),
            ],
          ),
        ),
        for (final issue in issues) IssueText(CreateStrings.issue(issue)),
      ],
    );
  }
}

/// My friends with a search field; tapping a row (de)selects them.
class _FriendPicker extends ConsumerWidget {
  const _FriendPicker({required this.search, required this.chosen});

  final TextEditingController search;
  final List<String> chosen;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final overview = ref.watch(friendsOverviewProvider);
    if (!overview.hasValue) {
      return const SkeletonList(
        count: 2,
        shrinkWrap: true,
        padding: EdgeInsets.zero,
      );
    }
    final friends = overview.requireValue.friends;
    if (friends.isEmpty) {
      return const EmptyState(
        icon: Icons.group_outlined,
        message: CreateStrings.noFriends,
      );
    }
    return ValueListenableBuilder(
      valueListenable: search,
      builder: (context, value, _) {
        final q = turkishLowerCase(value.text.trim());
        final shown = [
          for (final f in friends)
            if (q.isEmpty || turkishLowerCase(f.profile.fullName).contains(q))
              f,
        ];
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            GroupQuickPick(
              onPick: (ids) => ref
                  .read(createWizardProvider.notifier)
                  .update((d) => d.addInvites(ids)),
            ),
            TextField(
              key: const ValueKey('wizard-friend-search'),
              controller: search,
              decoration: const InputDecoration(
                hintText: CreateStrings.searchFriends,
                prefixIcon: Icon(Icons.search_rounded),
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            if (shown.isEmpty)
              const Padding(
                padding: EdgeInsets.all(AppSpacing.sm),
                child: Text(
                  CreateStrings.noFriendMatch,
                  style: AppTextStyles.bodySecondary,
                ),
              ),
            for (final f in shown)
              CheckboxListTile(
                key: ValueKey('wizard-friend-${f.profile.id}'),
                value: chosen.contains(f.profile.id),
                onChanged: (_) => ref
                    .read(createWizardProvider.notifier)
                    .update((d) => d.toggleInvite(f.profile.id)),
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.xs,
                ),
                secondary: UserAvatar(
                  userId: f.profile.id,
                  name: f.profile.fullName,
                  avatarUrl: f.profile.avatarUrl,
                  size: 36,
                ),
                title: Text(
                  f.profile.fullName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
          ],
        );
      },
    );
  }
}

/// Step 5 "Görevler ve bütçe": the task list (edit, reorder, remove, add)
/// and the per-person budget with a live total.
class TasksStep extends ConsumerStatefulWidget {
  const TasksStep({super.key, required this.showErrors});

  final bool showErrors;

  @override
  ConsumerState<TasksStep> createState() => _TasksStepState();
}

class _TasksStepState extends ConsumerState<TasksStep> {
  late final _budget = TextEditingController(
    text: (ref.read(createWizardProvider) ?? WizardDraft.scratch).budgetText,
  );

  static const _quickBudgets = [
    Money(25000),
    Money(50000),
    Money(75000),
    Money(100000),
  ];

  @override
  void dispose() {
    _budget.dispose();
    super.dispose();
  }

  void _update(WizardDraft Function(WizardDraft d) change) =>
      ref.read(createWizardProvider.notifier).update(change);

  Future<void> _edit(WizardTask? task) async {
    final result = await showAppSheet<TaskDraft>(
      context: context,
      builder: (_) => TaskEditSheet(initial: task),
    );
    if (result == null) return;
    _update(
      (d) => task == null
          ? d.addTask(result.title, result.category, note: result.note)
          : d.updateTask(
              task.id,
              result.title,
              result.category,
              note: result.note,
            ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final draft = ref.watch(createWizardProvider) ?? WizardDraft.scratch;
    final showTasks = ref.watch(capabilitiesProvider).tasks;
    final issues = widget.showErrors
        ? draft.issues(WizardStep.tasks, now: ref.read(clockProvider)())
        : const <WizardIssue>[];
    final budget = draft.budget;
    final total = draft.estimatedTotal;
    return WizardStepBody(
      step: WizardStep.tasks,
      children: [
        if (showTasks) ...[
          FieldLabel(
            CreateStrings.tasksTitle,
            trailing: Text(
              CreateStrings.taskCount(draft.tasks.length),
              style: AppTextStyles.bodySecondary,
            ),
          ),
          const Padding(
            padding: EdgeInsets.fromLTRB(
              AppSpacing.xs,
              0,
              AppSpacing.xs,
              AppSpacing.sm,
            ),
            child: Text(
              CreateStrings.tasksBody,
              style: AppTextStyles.bodySecondary,
            ),
          ),
          if (draft.tasks.isEmpty)
            const Padding(
              padding: EdgeInsets.all(AppSpacing.xs),
              child: Text(
                CreateStrings.noTasks,
                style: AppTextStyles.bodySecondary,
              ),
            ),
          for (final (i, task) in draft.tasks.indexed)
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.sm),
              child: _TaskRow(
                key: ValueKey('wizard-task-${task.id}'),
                task: task,
                first: i == 0,
                last: i == draft.tasks.length - 1,
                showError: widget.showErrors,
                onEdit: () => _edit(task),
                onMove: (delta) => _update((d) => d.moveTask(task.id, delta)),
                onRemove: () => _update((d) => d.removeTask(task.id)),
              ),
            ),
          OutlinedButton.icon(
            key: const ValueKey('wizard-add-task'),
            onPressed: () => _edit(null),
            icon: const Icon(Icons.add_rounded),
            label: const Text(CreateStrings.addTask),
          ),
        ],
        const FieldLabel(CreateStrings.budgetTitle),
        TextField(
          key: const ValueKey('wizard-budget'),
          controller: _budget,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: InputDecoration(
            hintText: CreateStrings.budgetHint,
            prefixIcon: const Icon(Icons.account_balance_wallet_outlined),
            suffixText: '₺',
            errorText: issues.contains(WizardIssue.budgetInvalid)
                ? CreateStrings.issue(WizardIssue.budgetInvalid)
                : null,
          ),
          onChanged: (v) => _update((d) => d.copyWith(budgetText: v)),
        ),
        const SizedBox(height: AppSpacing.sm),
        Wrap(
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.sm,
          children: [
            for (final amount in _quickBudgets)
              ChoiceChip(
                key: ValueKey('wizard-budget-${amount.kurus}'),
                label: Text(amount.format()),
                showCheckmark: false,
                selected: budget == amount,
                onSelected: (_) {
                  _budget.text = amount.toInput();
                  _update((d) => d.copyWith(budgetText: amount.toInput()));
                },
              ),
          ],
        ),
        const SizedBox(height: AppSpacing.md),
        InfoBox(
          icon: Icons.calculate_outlined,
          text: total == null || budget == null
              ? CreateStrings.noEstimate
              : CreateStrings.estimate(
                  total.format(),
                  budget.format(),
                  draft.expectedParticipants,
                ),
        ),
        if (issues.contains(WizardIssue.invalidTask))
          IssueText(CreateStrings.issue(WizardIssue.invalidTask)),
      ],
    );
  }
}

class _TaskRow extends StatelessWidget {
  const _TaskRow({
    super.key,
    required this.task,
    required this.first,
    required this.last,
    required this.showError,
    required this.onEdit,
    required this.onMove,
    required this.onRemove,
  });

  final WizardTask task;
  final bool first;
  final bool last;
  final bool showError;
  final VoidCallback onEdit;
  final void Function(int delta) onMove;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final error = showError
        ? TaskDraft.validateTitle(task.title) ??
              TaskDraft.validateNote(task.note)
        : null;
    return AppCard(
      onTap: onEdit,
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.sm,
        0,
        AppSpacing.sm,
      ),
      border: error == null ? null : Border.all(color: AppColors.error),
      child: Row(
        children: [
          Icon(task.category.icon, color: AppColors.accent),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(task.title, style: AppTextStyles.body),
                Text(
                  task.note ?? TasksStrings.category(task.category),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyles.bodySecondary,
                ),
                if (error != null)
                  Text(
                    TasksStrings.fieldError(error),
                    style: AppTextStyles.label.copyWith(color: AppColors.error),
                  ),
              ],
            ),
          ),
          PopupMenuButton<String>(
            key: ValueKey('wizard-task-menu-${task.id}'),
            tooltip: EventsStrings.menu,
            onSelected: (action) => switch (action) {
              'edit' => onEdit(),
              'up' => onMove(-1),
              'down' => onMove(1),
              _ => onRemove(),
            },
            itemBuilder: (_) => [
              const PopupMenuItem(
                value: 'edit',
                child: Text(CreateStrings.editTask),
              ),
              if (!first)
                const PopupMenuItem(
                  value: 'up',
                  child: Text(CreateStrings.moveUp),
                ),
              if (!last)
                const PopupMenuItem(
                  value: 'down',
                  child: Text(CreateStrings.moveDown),
                ),
              const PopupMenuItem(
                value: 'remove',
                child: Text(CreateStrings.removeTask),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Adds or edits a wizard task with the TaskDraft rules; pops the draft.
class TaskEditSheet extends StatefulWidget {
  const TaskEditSheet({super.key, this.initial});

  final WizardTask? initial;

  @override
  State<TaskEditSheet> createState() => _TaskEditSheetState();
}

class _TaskEditSheetState extends State<TaskEditSheet> {
  late final _title = TextEditingController(text: widget.initial?.title);
  late final _note = TextEditingController(text: widget.initial?.note);
  late TaskCategory _category = widget.initial?.category ?? TaskCategory.food;
  bool _tried = false;

  @override
  void dispose() {
    _title.dispose();
    _note.dispose();
    super.dispose();
  }

  void _save() {
    final draft = TaskDraft(
      title: _title.text,
      category: _category,
      note: _note.text,
    );
    if (draft.validate().isNotEmpty) {
      setState(() => _tried = true);
      return;
    }
    Navigator.pop(context, draft);
  }

  @override
  Widget build(BuildContext context) {
    final titleError = _tried ? TaskDraft.validateTitle(_title.text) : null;
    final noteError = _tried ? TaskDraft.validateNote(_note.text) : null;
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.screen,
        0,
        AppSpacing.screen,
        AppSpacing.xxl,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SheetTitle(
            widget.initial == null
                ? CreateStrings.addTask
                : CreateStrings.editTask,
          ),
          TextField(
            key: const ValueKey('wizard-task-title'),
            controller: _title,
            autofocus: widget.initial == null,
            textCapitalization: TextCapitalization.sentences,
            decoration: InputDecoration(
              labelText: CreateStrings.taskTitle,
              hintText: CreateStrings.taskTitleHint,
              errorText: titleError == null
                  ? null
                  : TasksStrings.fieldError(titleError),
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.sm,
            children: [
              for (final category in TaskCategory.values)
                ChoiceChip(
                  key: ValueKey('wizard-task-category-${category.name}'),
                  avatar: Icon(category.icon, size: 18),
                  label: Text(TasksStrings.category(category)),
                  showCheckmark: false,
                  selected: _category == category,
                  onSelected: (_) => setState(() => _category = category),
                ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          TextField(
            key: const ValueKey('wizard-task-note'),
            controller: _note,
            textCapitalization: TextCapitalization.sentences,
            decoration: InputDecoration(
              labelText: CreateStrings.taskNote,
              hintText: CreateStrings.taskNoteHint,
              errorText: noteError == null
                  ? null
                  : TasksStrings.fieldError(noteError),
            ),
          ),
          const SizedBox(height: AppSpacing.xl),
          GradientButton(
            label: CreateStrings.save,
            showArrow: false,
            onPressed: _save,
          ),
        ],
      ),
    );
  }
}

/// Step 6 "Özet": the preview and every part with a "Düzenle" shortcut.
class SummaryStep extends ConsumerWidget {
  const SummaryStep({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final draft = ref.watch(createWizardProvider) ?? WizardDraft.scratch;
    final controller = ref.read(createWizardProvider.notifier);
    final can = ref.watch(capabilitiesProvider);
    final now = ref.watch(clockProvider)();
    final invalid = draft.firstInvalidStep(now: now);
    final friendNames = {
      for (final f
          in ref.watch(friendsOverviewProvider).value?.friends ?? const [])
        f.profile.id: f.profile.fullName,
    };
    Widget section(
      WizardStep step,
      String title,
      List<Widget> lines, {
      String? name,
    }) => Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.md),
      child: AppCard(
        key: ValueKey('wizard-summary-${name ?? step.name}'),
        border: invalid == step ? Border.all(color: AppColors.error) : null,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    title,
                    style: AppTextStyles.title.copyWith(fontSize: 16),
                  ),
                ),
                TextButton.icon(
                  key: ValueKey('wizard-edit-${name ?? step.name}'),
                  onPressed: () => controller.goTo(step),
                  icon: const Icon(Icons.edit_outlined, size: 18),
                  label: const Text(CreateStrings.edit),
                ),
              ],
            ),
            ...lines,
            if (invalid == step)
              IssueText(
                CreateStrings.issue(draft.issues(step, now: now).first),
              ),
          ],
        ),
      ),
    );
    Widget line(IconData icon, String text) => Padding(
      padding: const EdgeInsets.only(top: AppSpacing.xs),
      child: IconLine(icon: icon, text: text, maxLines: 3),
    );

    final budget = draft.budget;
    final total = draft.estimatedTotal;
    return WizardStepBody(
      step: WizardStep.summary,
      children: [
        section(WizardStep.details, CreateStrings.summaryDetails, [
          line(Icons.category_outlined, EventsStrings.category(draft.category)),
          line(
            Icons.place_outlined,
            draft.location.trim().isEmpty
                ? CreateStrings.noLocation
                : draft.location.trim(),
          ),
          line(
            Icons.notes_rounded,
            draft.description.trim().isEmpty
                ? CreateStrings.noDescription
                : draft.description.trim(),
          ),
        ]),
        section(WizardStep.time, CreateStrings.summaryTime, [
          if (!can.poll || !draft.pollEnabled || draft.options.isEmpty)
            line(Icons.schedule_rounded, CreateStrings.timeLater)
          else
            for (final option in draft.options)
              line(Icons.event_outlined, formatEventTime(option)),
        ]),
        section(WizardStep.people, CreateStrings.summaryPeople, [
          if (draft.inviteIds.isEmpty || !can.friends)
            line(Icons.vpn_key_outlined, CreateStrings.inviteByCode)
          else
            for (final id in draft.inviteIds)
              line(Icons.person_outline_rounded, friendNames[id] ?? id),
          line(
            Icons.groups_outlined,
            CreateStrings.people(draft.expectedParticipants),
          ),
        ]),
        section(WizardStep.tasks, CreateStrings.summaryTasks, [
          if (can.tasks) ...[
            line(
              Icons.checklist_rounded,
              CreateStrings.taskCount(draft.tasks.length),
            ),
            for (final task in draft.tasks.take(4))
              line(task.category.icon, task.title),
            if (draft.tasks.length > 4)
              line(
                Icons.more_horiz_rounded,
                CreateStrings.andMore(draft.tasks.length - 4),
              ),
          ] else
            line(Icons.checklist_rounded, CreateStrings.tasksUnavailable),
        ]),
        section(WizardStep.tasks, CreateStrings.summaryBudget, name: 'budget', [
          line(
            Icons.account_balance_wallet_outlined,
            budget == null
                ? CreateStrings.noBudget
                : CreateStrings.estimate(
                    total!.format(),
                    budget.format(),
                    draft.expectedParticipants,
                  ),
          ),
        ]),
      ],
    );
  }
}
