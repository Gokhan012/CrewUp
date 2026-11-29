import '../../../core/widgets/snack.dart';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_spacing.dart';
import '../../../app/theme/app_text_styles.dart';
import '../../../app/theme/app_theme.dart';
import '../../../core/capabilities.dart';
import '../../../core/clock.dart';
import '../../../core/formatters.dart';
import '../../../core/turkish_text.dart';
import '../../../core/widgets/app_card.dart';
import '../../events/domain/event.dart';
import '../../events/domain/event_draft.dart';
import '../../events/presentation/events_providers.dart';
import '../../events/presentation/events_strings.dart';
import '../../events/presentation/widgets/event_widgets.dart';
import '../../poll/domain/poll.dart';
import '../../poll/presentation/poll_strings.dart';
import '../domain/create_template.dart';
import '../domain/create_wizard.dart';
import 'create_strings.dart';
import 'create_wizard_controller.dart';
import 'wizard_widgets.dart';

/// Step 1 "Tür": a blank start with a category, or a template that fills
/// the later steps.
class TypeStep extends ConsumerWidget {
  const TypeStep({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final draft = ref.watch(createWizardProvider) ?? WizardDraft.scratch;
    final controller = ref.read(createWizardProvider.notifier);
    final now = ref.watch(clockProvider)();
    return WizardStepBody(
      step: WizardStep.type,
      showPreview: false,
      children: [
        const FieldLabel(CreateStrings.blankStart),
        const Padding(
          padding: EdgeInsets.fromLTRB(
            AppSpacing.xs,
            0,
            AppSpacing.xs,
            AppSpacing.md,
          ),
          child: Text(
            CreateStrings.blankStartBody,
            style: AppTextStyles.bodySecondary,
          ),
        ),
        TwoColumnGrid(
          children: [
            for (final category in EventCategory.values)
              ChoiceCard(
                key: ValueKey('wizard-category-${category.name}'),
                category: category,
                title: EventsStrings.category(category),
                selected:
                    draft.templateId == null && draft.category == category,
                onTap: () => controller.update((d) => d.startBlank(category)),
              ),
          ],
        ),
        const FieldLabel(CreateStrings.templateStart),
        const Padding(
          padding: EdgeInsets.fromLTRB(
            AppSpacing.xs,
            0,
            AppSpacing.xs,
            AppSpacing.md,
          ),
          child: Text(
            CreateStrings.templateStartBody,
            style: AppTextStyles.bodySecondary,
          ),
        ),
        TwoColumnGrid(
          children: [
            for (final template in createTemplates)
              ChoiceCard(
                key: ValueKey('wizard-template-${template.id}'),
                category: template.category,
                title: template.title,
                subtitle: CreateStrings.taskCount(template.tasks.length),
                selected: draft.templateId == template.id,
                onTap: () =>
                    controller.update((d) => d.applyTemplate(template, now)),
              ),
          ],
        ),
      ],
    );
  }
}

/// Step 2 "Detaylar": title, description and location (with quick chips
/// from my earlier events and common places).
class DetailsStep extends ConsumerStatefulWidget {
  const DetailsStep({super.key, required this.showErrors});

  final bool showErrors;

  @override
  ConsumerState<DetailsStep> createState() => _DetailsStepState();
}

class _DetailsStepState extends ConsumerState<DetailsStep> {
  late final WizardDraft _initial =
      ref.read(createWizardProvider) ?? WizardDraft.scratch;
  late final _title = TextEditingController(text: _initial.title);
  late final _description = TextEditingController(text: _initial.description);
  late final _location = TextEditingController(text: _initial.location);

  @override
  void dispose() {
    _title.dispose();
    _description.dispose();
    _location.dispose();
    super.dispose();
  }

  void _update(WizardDraft Function(WizardDraft d) change) =>
      ref.read(createWizardProvider.notifier).update(change);

  /// Up to three places of my earlier events (newest first), then the
  /// common ones.
  List<String> _places() {
    final mine = [...?ref.watch(myEventsProvider).value?.map((e) => e.event)]
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    final common = {
      for (final place in CreateStrings.commonLocations)
        turkishLowerCase(place),
    };
    final seen = <String>{};
    final recent = <String>[];
    for (final event in mine) {
      final place = event.location?.trim() ?? '';
      final key = turkishLowerCase(place);
      if (place.isEmpty || common.contains(key) || !seen.add(key)) continue;
      recent.add(place);
      if (recent.length == 3) break;
    }
    return [...recent, ...CreateStrings.commonLocations];
  }

  @override
  Widget build(BuildContext context) {
    final draft = ref.watch(createWizardProvider) ?? WizardDraft.scratch;
    final issues = widget.showErrors
        ? draft.issues(WizardStep.details, now: ref.read(clockProvider)())
        : const <WizardIssue>[];
    String? error(List<WizardIssue> kinds) {
      final found = issues.where(kinds.contains);
      return found.isEmpty ? null : CreateStrings.issue(found.first);
    }

    return WizardStepBody(
      step: WizardStep.details,
      children: [
        const FieldLabel(CreateStrings.titleLabel),
        TextField(
          key: const ValueKey('wizard-title'),
          controller: _title,
          textCapitalization: TextCapitalization.sentences,
          textInputAction: TextInputAction.next,
          maxLength: EventDraft.titleMax,
          maxLengthEnforcement: MaxLengthEnforcement.none,
          decoration: InputDecoration(
            hintText: CreateStrings.titleHint,
            prefixIcon: const Icon(Icons.edit_outlined),
            errorText: error(const [
              WizardIssue.titleRequired,
              WizardIssue.titleTooShort,
              WizardIssue.titleTooLong,
            ]),
          ),
          onChanged: (v) => _update((d) => d.copyWith(title: v)),
        ),
        const FieldLabel(CreateStrings.descriptionLabel),
        Theme(
          data: AppTheme.multiline(Theme.of(context)),
          child: TextField(
            key: const ValueKey('wizard-description'),
            controller: _description,
            textCapitalization: TextCapitalization.sentences,
            minLines: 3,
            maxLines: 6,
            maxLength: EventDraft.descriptionMax,
            maxLengthEnforcement: MaxLengthEnforcement.none,
            decoration: InputDecoration(
              hintText: CreateStrings.descriptionHint,
              errorText: error(const [WizardIssue.descriptionTooLong]),
            ),
            onChanged: (v) => _update((d) => d.copyWith(description: v)),
          ),
        ),
        const FieldLabel(CreateStrings.locationLabel),
        TextField(
          key: const ValueKey('wizard-location'),
          controller: _location,
          textCapitalization: TextCapitalization.sentences,
          maxLength: EventDraft.locationMax,
          maxLengthEnforcement: MaxLengthEnforcement.none,
          decoration: InputDecoration(
            hintText: CreateStrings.locationHint,
            prefixIcon: const Icon(Icons.place_outlined),
            errorText: error(const [WizardIssue.locationTooLong]),
          ),
          onChanged: (v) => _update((d) => d.copyWith(location: v)),
        ),
        Wrap(
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.sm,
          children: [
            for (final place in _places())
              ChoiceChip(
                key: ValueKey('wizard-place-$place'),
                label: Text(place),
                showCheckmark: false,
                selected: draft.location.trim() == place,
                onSelected: (_) {
                  _location.text = place;
                  _update((d) => d.copyWith(location: place));
                },
              ),
          ],
        ),
      ],
    );
  }
}

/// Step 3 "Zaman": suggested start times for the poll (quick chips and a
/// date-time picker), or "later".
class TimeStep extends ConsumerWidget {
  const TimeStep({super.key, required this.showErrors});

  final bool showErrors;

  Future<void> _pickCustom(BuildContext context, WidgetRef ref) async {
    final now = ref.read(clockProvider)();
    final tomorrow = DateTime(now.year, now.month, now.day + 1);
    final date = await showDatePicker(
      context: context,
      initialDate: tomorrow,
      firstDate: DateTime(now.year, now.month, now.day),
      lastDate: DateTime(now.year + 1, now.month, now.day),
    );
    if (date == null || !context.mounted) return;
    final time = await showTimePicker(
      context: context,
      initialTime: const TimeOfDay(hour: 19, minute: 0),
    );
    if (time == null || !context.mounted) return;
    _add(
      context,
      ref,
      DateTime(date.year, date.month, date.day, time.hour, time.minute),
    );
  }

  void _add(BuildContext context, WidgetRef ref, DateTime at) {
    final error = ref.read(createWizardProvider.notifier).addOption(at);
    if (error != null) showMessage(context, PollStrings.optionError(error));
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final draft = ref.watch(createWizardProvider) ?? WizardDraft.scratch;
    final controller = ref.read(createWizardProvider.notifier);
    final now = ref.watch(clockProvider)();
    final pollAvailable = ref.watch(capabilitiesProvider).poll;
    final issues = showErrors
        ? draft.issues(WizardStep.time, now: now)
        : const <WizardIssue>[];

    if (!pollAvailable) {
      return const WizardStepBody(
        step: WizardStep.time,
        children: [
          InfoBox(
            icon: Icons.schedule_rounded,
            text: CreateStrings.pollUnavailable,
          ),
        ],
      );
    }

    return WizardStepBody(
      step: WizardStep.time,
      children: [
        AppCard(
          padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
          // Its own Material, so the tile's ripple shows above the card.
          child: Material(
            type: MaterialType.transparency,
            child: SwitchListTile(
              key: const ValueKey('wizard-poll-switch'),
              value: draft.pollEnabled,
              onChanged: (on) =>
                  controller.update((d) => d.copyWith(pollEnabled: on)),
              title: const Text(
                CreateStrings.pollSwitch,
                style: AppTextStyles.body,
              ),
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        InfoBox(
          icon: draft.pollEnabled
              ? Icons.how_to_vote_outlined
              : Icons.schedule_rounded,
          text: draft.pollEnabled
              ? CreateStrings.pollExplain
              : CreateStrings.pollOff,
        ),
        if (draft.pollEnabled) ...[
          const FieldLabel(CreateStrings.quickTimes),
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.sm,
            children: [
              for (final (rule, at) in quickSlots(now))
                FilterChip(
                  key: ValueKey('wizard-quick-${at.toIso8601String()}'),
                  label: Text(
                    '${CreateStrings.slotLabel(rule)} · ${CreateStrings.slotDate(at)}',
                  ),
                  selected: draft.options.contains(at),
                  onSelected: (on) => on
                      ? _add(context, ref, at)
                      : controller.update((d) => d.removeOption(at)),
                ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          OutlinedButton.icon(
            key: const ValueKey('wizard-add-time'),
            onPressed: draft.options.length >= PollRules.maxOptions
                ? null
                : () => _pickCustom(context, ref),
            icon: const Icon(Icons.edit_calendar_outlined),
            label: const Text(CreateStrings.addCustomTime),
          ),
          FieldLabel(
            CreateStrings.yourOptions,
            trailing: Text(
              CreateStrings.optionCount(
                draft.options.length,
                PollRules.maxOptions,
              ),
              style: AppTextStyles.bodySecondary,
            ),
          ),
          if (draft.options.isEmpty)
            const Padding(
              padding: EdgeInsets.only(left: AppSpacing.xs),
              child: Text(
                CreateStrings.noOptions,
                style: AppTextStyles.bodySecondary,
              ),
            ),
          for (final option in draft.options)
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.sm),
              child: AppCard(
                key: ValueKey('wizard-option-${option.toIso8601String()}'),
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.lg,
                  AppSpacing.xs,
                  AppSpacing.xs,
                  AppSpacing.xs,
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: IconLine(
                        icon: Icons.event_outlined,
                        color: option.isAfter(now)
                            ? AppColors.textPrimary
                            : AppColors.error,
                        text: formatEventTime(option),
                      ),
                    ),
                    IconButton(
                      tooltip: CreateStrings.removeOption,
                      icon: const Icon(Icons.close_rounded),
                      onPressed: () =>
                          controller.update((d) => d.removeOption(option)),
                    ),
                  ],
                ),
              ),
            ),
        ],
        for (final issue in issues) IssueText(CreateStrings.issue(issue)),
      ],
    );
  }
}
