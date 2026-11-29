import '../../../core/widgets/snack.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/widgets/app_sheet.dart';
import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_text_styles.dart';
import '../../../app/theme/app_theme.dart';
import '../../../core/turkish_text.dart';
import '../../../core/widgets/gradient_button.dart';
import '../../auth/presentation/auth_providers.dart';
import '../../events/presentation/events_strings.dart';
import '../domain/task.dart';
import '../domain/task_failure.dart';
import '../domain/task_templates.dart';
import 'task_styles.dart';
import 'tasks_providers.dart';
import 'tasks_strings.dart';

/// Shows a task error as a snack bar. Never shows raw exception text.
void showTaskError(BuildContext context, Object error) {
  final failure = error is TaskFailure ? error : UnknownTaskFailure(error);
  showMessage(context, TasksStrings.failure(failure));
}

/// Bottom sheet to add a task, or to edit [task].
Future<void> showTaskFormSheet(
  BuildContext context, {
  required String eventId,
  required List<Task> existing,
  Task? task,
}) => showAppSheet<void>(
  context: context,
  builder: (_) =>
      _TaskFormSheet(eventId: eventId, existing: existing, task: task),
);

class _TaskFormSheet extends ConsumerStatefulWidget {
  const _TaskFormSheet({
    required this.eventId,
    required this.existing,
    this.task,
  });

  final String eventId;
  final List<Task> existing;
  final Task? task;

  @override
  ConsumerState<_TaskFormSheet> createState() => _TaskFormSheetState();
}

class _TaskFormSheetState extends ConsumerState<_TaskFormSheet> {
  final _formKey = GlobalKey<FormState>();
  late final _title = TextEditingController(text: widget.task?.title);
  late final _note = TextEditingController(text: widget.task?.note);
  late TaskCategory _category = widget.task?.category ?? TaskCategory.food;
  bool _saving = false;

  @override
  void dispose() {
    _title.dispose();
    _note.dispose();
    super.dispose();
  }

  /// Another task with the same normalized title (a soft warning only).
  bool get _isDuplicate {
    final key = normalizeTitle(_title.text);
    return key.isNotEmpty &&
        widget.existing.any(
          (t) => t.id != widget.task?.id && normalizeTitle(t.title) == key,
        );
  }

  Future<void> _save() async {
    final user = ref.read(currentUserProvider);
    if (_saving || user == null || !_formKey.currentState!.validate()) return;
    setState(() => _saving = true);
    final draft = TaskDraft(
      title: _title.text,
      category: _category,
      note: _note.text,
    );
    final repository = ref.read(taskRepositoryProvider);
    try {
      final task = widget.task;
      if (task == null) {
        await repository.addTask(widget.eventId, draft, userId: user.id);
      } else {
        await repository.updateTask(task.id, draft, userId: user.id);
      }
      if (mounted) Navigator.pop(context);
    } catch (error) {
      if (mounted) showTaskError(context, error);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  String? _message(TaskFieldError? error) =>
      error == null ? null : TasksStrings.fieldError(error);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                widget.task == null
                    ? TasksStrings.addTask
                    : TasksStrings.editTask,
                style: AppTextStyles.headline,
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _title,
                autofocus: widget.task == null,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(
                  hintText: TasksStrings.titleHint,
                  prefixIcon: Icon(Icons.edit_outlined),
                ),
                onChanged: (_) => setState(() {}),
                validator: (v) => _message(TaskDraft.validateTitle(v)),
              ),
              if (_isDuplicate)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.info_outline_rounded,
                        size: 18,
                        color: AppColors.tileOrange,
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          TasksStrings.duplicateHint,
                          style: AppTextStyles.label.copyWith(
                            color: AppColors.tileOrange,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              const SizedBox(height: 16),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final category in TaskCategory.values)
                    ChoiceChip(
                      avatar: Icon(category.icon, size: 18),
                      showCheckmark: false,
                      label: Text(TasksStrings.category(category)),
                      selected: _category == category,
                      onSelected: (_) => setState(() => _category = category),
                    ),
                ],
              ),
              const SizedBox(height: 16),
              Theme(
                data: AppTheme.multiline(Theme.of(context)),
                child: TextFormField(
                  controller: _note,
                  minLines: 2,
                  maxLines: 4,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: const InputDecoration(
                    hintText: TasksStrings.noteHint,
                  ),
                  validator: (v) => _message(TaskDraft.validateNote(v)),
                ),
              ),
              const SizedBox(height: 20),
              GradientButton(
                label: widget.task == null
                    ? TasksStrings.add
                    : TasksStrings.save,
                isLoading: _saving,
                showArrow: false,
                onPressed: _save,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Bottom sheet previewing [template]: existing titles are shown as skipped.
Future<void> showTemplateSheet(
  BuildContext context, {
  required String eventId,
  required EventTemplate template,
  required List<Task> existing,
}) => showAppSheet<void>(
  context: context,
  builder: (_) =>
      _TemplateSheet(eventId: eventId, template: template, existing: existing),
);

class _TemplateSheet extends ConsumerStatefulWidget {
  const _TemplateSheet({
    required this.eventId,
    required this.template,
    required this.existing,
  });

  final String eventId;
  final EventTemplate template;
  final List<Task> existing;

  @override
  ConsumerState<_TemplateSheet> createState() => _TemplateSheetState();
}

class _TemplateSheetState extends ConsumerState<_TemplateSheet> {
  bool _saving = false;

  Future<void> _add() async {
    final user = ref.read(currentUserProvider);
    if (_saving || user == null) return;
    setState(() => _saving = true);
    final messenger = ScaffoldMessenger.of(context);
    try {
      final added = await ref
          .read(taskRepositoryProvider)
          .addTasksFromTemplate(
            widget.eventId,
            widget.template,
            userId: user.id,
          );
      if (mounted) Navigator.pop(context);
      messenger.showSnackBar(
        SnackBar(content: Text(TasksStrings.added(added.length))),
      );
    } catch (error) {
      if (mounted) showTaskError(context, error);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final existing = {for (final t in widget.existing) normalizeTitle(t.title)};
    final newCount = widget.template.tasks
        .where((t) => !existing.contains(normalizeTitle(t.title)))
        .length;

    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.8,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
              child: Text(
                TasksStrings.templateTitle(
                  EventsStrings.category(widget.template.category),
                ),
                style: AppTextStyles.headline,
              ),
            ),
            Flexible(
              child: SingleChildScrollView(
                child: Column(
                  children: [
                    for (final item in widget.template.tasks)
                      _TemplateRow(
                        item: item,
                        exists: existing.contains(normalizeTitle(item.title)),
                      ),
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
              child: GradientButton(
                label: TasksStrings.addCount(newCount),
                isLoading: _saving,
                showArrow: false,
                onPressed: newCount == 0 ? null : _add,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TemplateRow extends StatelessWidget {
  const _TemplateRow({required this.item, required this.exists});

  final TemplateTask item;
  final bool exists;

  @override
  Widget build(BuildContext context) {
    final color = exists ? AppColors.textSecondary : AppColors.textPrimary;
    return ListTile(
      leading: Icon(item.category.icon, color: color),
      title: Text(
        item.title,
        style: AppTextStyles.body.copyWith(
          color: color,
          decoration: exists ? TextDecoration.lineThrough : null,
        ),
      ),
      subtitle: Text(TasksStrings.category(item.category)),
      trailing: exists
          ? Text(
              TasksStrings.alreadyExists,
              style: AppTextStyles.label.copyWith(
                color: AppColors.textSecondary,
              ),
            )
          : const Icon(Icons.add_rounded, color: AppColors.accent),
    );
  }
}
