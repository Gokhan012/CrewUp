import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_radii.dart';
import '../../../app/theme/app_spacing.dart';
import '../../../app/theme/app_text_styles.dart';
import '../../../core/clock.dart';
import '../../../core/widgets/app_card.dart';
import '../../auth/presentation/auth_providers.dart';
import '../../events/domain/event.dart';
import '../../events/domain/event_member.dart';
import '../../events/presentation/widgets/event_widgets.dart';
import '../domain/create_wizard.dart';
import 'create_strings.dart';
import 'create_wizard_controller.dart';

/// The event as it will look in lists, built from [draft] (not saved).
Event previewEvent(
  WizardDraft draft, {
  required String ownerId,
  required DateTime now,
}) {
  final title = draft.title.trim();
  final location = draft.location.trim();
  final description = draft.description.trim();
  return Event(
    id: 'preview',
    ownerId: ownerId,
    title: title.isEmpty ? CreateStrings.untitled : title,
    description: description.isEmpty ? null : description,
    location: location.isEmpty ? null : location,
    category: draft.category,
    inviteCode: '',
    createdAt: now,
    budgetPerPerson: draft.budget,
  );
}

/// The live preview: the same card the events list shows (as the owner,
/// "Katılıyor"), updated while typing. Not tappable.
class WizardPreview extends ConsumerWidget {
  const WizardPreview({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final draft = ref.watch(createWizardProvider) ?? WizardDraft.scratch;
    final event = previewEvent(
      draft,
      ownerId: ref.watch(currentUserProvider.select((user) => user?.id)) ?? '',
      now: ref.watch(clockProvider)(),
    );
    return Semantics(
      label: CreateStrings.preview,
      child: IgnorePointer(
        child: EventCard(
          key: const ValueKey('wizard-preview'),
          event: event,
          onTap: () {},
          trailing: const RsvpChip(rsvp: Rsvp.yes),
        ),
      ),
    );
  }
}

/// A wizard step's scrolling content: the step title, the live preview
/// (steps 2-5) and the step's own widgets.
class WizardStepBody extends StatelessWidget {
  const WizardStepBody({
    super.key,
    required this.step,
    required this.children,
    this.showPreview = true,
  });

  final WizardStep step;
  final List<Widget> children;
  final bool showPreview;

  @override
  Widget build(BuildContext context) {
    // Not a ListView: steps are short and every field stays built (also
    // for tests and validation marks further down).
    return SingleChildScrollView(
      key: ValueKey('wizard-step-${step.name}'),
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.screen,
        AppSpacing.sm,
        AppSpacing.screen,
        AppSpacing.xxl,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(CreateStrings.stepTitle(step), style: AppTextStyles.headline),
          const SizedBox(height: AppSpacing.md),
          if (showPreview) ...[
            const WizardPreview(),
            const SizedBox(height: AppSpacing.xl),
          ],
          ...children,
        ],
      ),
    );
  }
}

/// A small label above a field or a group.
class FieldLabel extends StatelessWidget {
  const FieldLabel(this.text, {super.key, this.trailing});

  final String text;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(
      AppSpacing.xs,
      AppSpacing.lg,
      AppSpacing.xs,
      AppSpacing.sm,
    ),
    child: Row(
      children: [
        Expanded(
          child: Text(text, style: AppTextStyles.label.copyWith(fontSize: 14)),
        ),
        ?trailing,
      ],
    ),
  );
}

/// A Turkish validation message under a group of fields.
class IssueText extends StatelessWidget {
  const IssueText(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: AppSpacing.sm, left: AppSpacing.xs),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Icon(
          Icons.error_outline_rounded,
          size: 18,
          color: AppColors.error,
        ),
        const SizedBox(width: AppSpacing.xs),
        Expanded(
          child: Text(
            text,
            style: AppTextStyles.bodySecondary.copyWith(color: AppColors.error),
          ),
        ),
      ],
    ),
  );
}

/// A soft info box (invite code, how the vote works).
class InfoBox extends StatelessWidget {
  const InfoBox({
    super.key,
    required this.icon,
    required this.text,
    this.title,
  });

  final IconData icon;
  final String? title;
  final String text;

  @override
  Widget build(BuildContext context) => Container(
    padding: AppSpacing.cardPadding,
    decoration: BoxDecoration(
      color: AppColors.accentSoft,
      borderRadius: AppRadii.tileRadius,
    ),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, color: AppColors.accent),
        const SizedBox(width: AppSpacing.md),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (title != null)
                Text(title!, style: AppTextStyles.title.copyWith(fontSize: 15)),
              Text(text, style: AppTextStyles.bodySecondary),
            ],
          ),
        ),
      ],
    ),
  );
}

/// [children] in two columns; each row as tall as its tallest card.
class TwoColumnGrid extends StatelessWidget {
  const TwoColumnGrid({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        for (var i = 0; i < children.length; i += 2) ...[
          if (i > 0) const SizedBox(height: AppSpacing.md),
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(child: children[i]),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: i + 1 < children.length
                      ? children[i + 1]
                      : const SizedBox.shrink(),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

/// A selectable big card: category or template, icon on top.
class ChoiceCard extends StatelessWidget {
  const ChoiceCard({
    super.key,
    required this.category,
    required this.title,
    required this.selected,
    required this.onTap,
    this.subtitle,
  });

  final EventCategory category;
  final String title;
  final String? subtitle;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      selected: selected,
      button: true,
      child: AppCard(
        onTap: onTap,
        padding: const EdgeInsets.all(AppSpacing.md),
        border: Border.all(
          color: selected ? AppColors.accent : AppColors.card,
          width: 2,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                CategoryBadge(category: category, size: 44),
                const Spacer(),
                if (selected)
                  const Icon(
                    Icons.check_circle_rounded,
                    color: AppColors.accent,
                    semanticLabel: CreateStrings.selected,
                  ),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(
              title,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: AppTextStyles.title.copyWith(fontSize: 15),
            ),
            if (subtitle != null) ...[
              const SizedBox(height: AppSpacing.xxs),
              Text(
                subtitle!,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: AppTextStyles.label.copyWith(
                  color: AppColors.textSecondary,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Six segments with the step names; reached steps can be tapped.
class StepProgress extends StatelessWidget {
  const StepProgress({super.key, required this.draft, required this.onTap});

  final WizardDraft draft;
  final void Function(WizardStep step) onTap;

  /// Below this width (in unscaled text units) the six names don't fit:
  /// only the bars, and one line with the current step.
  static const namesMinWidth = 340.0;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: CreateStrings.progressLabel(draft.step),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final textScale = MediaQuery.textScalerOf(context).scale(1);
          final names = constraints.maxWidth / textScale >= namesMinWidth;
          final bars = Row(
            children: [
              for (final step in WizardStep.values)
                Expanded(
                  child: _Segment(
                    step: step,
                    done: step.index < draft.step.index,
                    current: step == draft.step,
                    reachable: step.index <= draft.furthest.index,
                    showName: names,
                    onTap: () => onTap(step),
                  ),
                ),
            ],
          );
          if (names) return bars;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              bars,
              ExcludeSemantics(
                child: Padding(
                  padding: const EdgeInsets.only(left: AppSpacing.xxs),
                  child: Text(
                    CreateStrings.draftStep(draft.step),
                    style: AppTextStyles.label.copyWith(
                      color: AppColors.accent,
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _Segment extends StatelessWidget {
  const _Segment({
    required this.step,
    required this.done,
    required this.current,
    required this.reachable,
    required this.showName,
    required this.onTap,
  });

  final WizardStep step;
  final bool done;
  final bool current;
  final bool reachable;
  final bool showName;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = current || done ? AppColors.accent : AppColors.border;
    return ExcludeSemantics(
      child: InkWell(
        key: ValueKey('wizard-progress-${step.name}'),
        borderRadius: AppRadii.smallRadius,
        onTap: reachable && !current ? onTap : null,
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.xxs,
            vertical: AppSpacing.xs,
          ),
          child: Column(
            children: [
              Container(
                height: 4,
                decoration: BoxDecoration(
                  color: color,
                  borderRadius: AppRadii.pillRadius,
                ),
              ),
              if (showName) ...[
                const SizedBox(height: AppSpacing.xs),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    CreateStrings.stepName(step),
                    maxLines: 1,
                    style: AppTextStyles.label.copyWith(
                      fontSize: 11,
                      color: current
                          ? AppColors.accent
                          : AppColors.textSecondary,
                      fontWeight: current ? FontWeight.w700 : FontWeight.w500,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
