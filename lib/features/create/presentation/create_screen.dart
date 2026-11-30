import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/routes.dart';
import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_radii.dart';
import '../../../app/theme/app_spacing.dart';
import '../../../app/theme/app_text_styles.dart';
import '../../../core/widgets/app_header.dart';
import '../../../core/capabilities.dart';
import '../../../core/clock.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/app_sheet.dart';
import '../../../core/widgets/confirm_dialog.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/fade_switcher.dart';
import '../../../core/widgets/press_scale.dart';
import '../../../core/widgets/section_header.dart';
import '../../../core/widgets/skeleton.dart';
import '../../events/domain/event.dart';
import '../../events/domain/event_member.dart';
import '../../events/presentation/events_providers.dart';
import '../../events/presentation/events_strings.dart';
import '../../events/presentation/widgets/event_widgets.dart';
import '../../tasks/domain/task.dart';
import '../../tasks/presentation/tasks_providers.dart';
import '../domain/create_prefill.dart';
import '../domain/create_template.dart';
import '../domain/create_wizard.dart';
import '../../profile/presentation/widgets/profile_action.dart';
import 'create_strings.dart';
import 'friend_picker_sheet.dart';
import 'create_wizard_controller.dart';
import 'wizard_widgets.dart';

/// "Oluştur" tab: the entry of the create wizard. "Yeni etkinlik planla"
/// starts it on step 1; a template, a past event or chosen friends start
/// it prefilled; an unfinished draft can be resumed or discarded. Works in
/// both modes; the friends section only with the friends flag.
class CreateScreen extends ConsumerStatefulWidget {
  const CreateScreen({super.key});

  @override
  ConsumerState<CreateScreen> createState() => _CreateScreenState();
}

class _CreateScreenState extends ConsumerState<CreateScreen> {
  final _search = TextEditingController();
  EventCategory? _category;

  /// The past event whose tasks are being loaded.
  String? _copying;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  CreateWizardController get _wizard => ref.read(createWizardProvider.notifier);

  /// Starts a new plan with [start], after asking if it would replace an
  /// unfinished draft, then opens the wizard.
  Future<void> _startWizard(
    void Function(CreateWizardController wizard) start,
  ) async {
    final current = ref.read(createWizardProvider);
    if (current != null && current.hasContent) {
      final replace = await showConfirmDialog(
        context,
        title: CreateStrings.replaceTitle,
        body: CreateStrings.replaceBody,
        action: CreateStrings.replace,
        cancel: CreateStrings.keep,
      );
      if (!replace || !mounted) return;
    }
    start(_wizard);
    if (mounted) context.push(AppRoutes.createEvent);
  }

  void _resume() => context.push(AppRoutes.createEvent);

  Future<void> _discard() async {
    final ok = await showConfirmDialog(
      context,
      title: CreateStrings.discardTitle,
      body: CreateStrings.discardBody,
      action: CreateStrings.discard,
      cancel: CreateStrings.keep,
    );
    if (ok) _wizard.discard();
  }

  /// The current tasks of [eventId], through the same provider the tasks
  /// screen uses (a live listener, closed once the first value is in).
  Future<List<Task>> _readTasks(String eventId) {
    final completer = Completer<List<Task>>();
    final subscription = ref.listenManual(tasksProvider(eventId), (_, next) {
      if (completer.isCompleted) return;
      if (next.hasValue) {
        completer.complete(next.requireValue);
      } else if (next.hasError) {
        completer.completeError(next.error!);
      }
    }, fireImmediately: true);
    return completer.future.whenComplete(subscription.close);
  }

  Future<void> _copyFrom(Event event) async {
    if (_copying != null) return;
    setState(() => _copying = event.id);
    List<Task> tasks;
    try {
      tasks = ref.read(capabilitiesProvider).tasks
          ? await _readTasks(event.id)
          : const <Task>[];
    } catch (_) {
      // Without the tasks: the details are still worth copying.
      tasks = const [];
    } finally {
      if (mounted) setState(() => _copying = null);
    }
    if (!mounted) return;
    await _startWizard(
      (w) => w.startFromPrefill(
        CreatePrefill.fromPastEvent(event, tasks),
        WizardSource.pastEvent,
      ),
    );
  }

  Future<void> _pickFriends() async {
    final ids = await showAppSheet<List<String>>(
      context: context,
      builder: (_) => const FriendPickerSheet(),
    );
    if (ids == null || ids.isEmpty || !mounted) return;
    await _startWizard(
      (w) => w.startFromPrefill(
        CreatePrefill.withFriends(ids),
        WizardSource.friends,
        step: WizardStep.type,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final capabilities = ref.watch(capabilitiesProvider);
    final draft = ref.watch(createWizardProvider);
    final templates = filterTemplates(
      createTemplates,
      query: _search.text,
      category: _category,
    );
    return Scaffold(
      appBar: AppHeader.title(
        CreateStrings.title,
        actions: const [ProfileAction()],
      ).asAppBar(),
      // Not a ListView: a dozen cards, all built, so every section can be
      // scrolled to directly.
      body: SingleChildScrollView(
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        padding: EdgeInsets.fromLTRB(
          AppSpacing.screen,
          AppSpacing.xs,
          AppSpacing.screen,
          AppSpacing.scrollBottom(context),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _PlanCard(
              key: const ValueKey('create-plan'),
              onTap: () => _startWizard((w) => w.startScratch()),
            ),
            const SizedBox(height: AppSpacing.md),
            if (draft != null && draft.hasContent) ...[
              _DraftCard(
                key: const ValueKey('create-draft'),
                draft: draft,
                onResume: _resume,
                onDiscard: _discard,
              ),
              const SizedBox(height: AppSpacing.md),
            ],
            _ActionCard(
              key: const ValueKey('create-join'),
              icon: Icons.vpn_key_outlined,
              title: CreateStrings.join,
              body: CreateStrings.joinBody,
              onTap: () => context.push(AppRoutes.joinEvent),
            ),
            if (capabilities.friends) ...[
              const SizedBox(height: AppSpacing.md),
              _ActionCard(
                key: const ValueKey('create-friends'),
                icon: Icons.group_add_outlined,
                title: CreateStrings.withFriends,
                body: CreateStrings.withFriendsBody,
                onTap: _pickFriends,
              ),
            ],
            const SizedBox(height: AppSpacing.xxl),
            const SectionHeader(
              icon: Icons.bolt_rounded,
              title: CreateStrings.quickStart,
            ),
            const Text(
              CreateStrings.quickStartBody,
              style: AppTextStyles.bodySecondary,
            ),
            const SizedBox(height: AppSpacing.md),
            TextField(
              controller: _search,
              textInputAction: TextInputAction.search,
              decoration: InputDecoration(
                hintText: CreateStrings.searchTemplates,
                prefixIcon: const Icon(Icons.search_rounded),
                suffixIcon: _search.text.isEmpty
                    ? null
                    : IconButton(
                        tooltip: CreateStrings.clearSearch,
                        icon: const Icon(Icons.close_rounded),
                        onPressed: () => setState(_search.clear),
                      ),
              ),
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: AppSpacing.md),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  for (final c in <EventCategory?>[
                    null,
                    ...EventCategory.values,
                  ])
                    Padding(
                      padding: const EdgeInsets.only(right: AppSpacing.sm),
                      child: ChoiceChip(
                        key: ValueKey('template-filter-${c?.name ?? 'all'}'),
                        label: Text(
                          c == null
                              ? CreateStrings.all
                              : EventsStrings.category(c),
                        ),
                        selected: _category == c,
                        showCheckmark: false,
                        onSelected: (_) => setState(() => _category = c),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            if (templates.isEmpty)
              const EmptyState(
                icon: Icons.search_off_rounded,
                message: CreateStrings.noTemplates,
              )
            else
              TwoColumnGrid(
                children: [
                  for (final t in templates)
                    _TemplateTile(
                      key: ValueKey('template-${t.id}'),
                      template: t,
                      onTap: () => _startWizard((w) => w.startFromTemplate(t)),
                    ),
                ],
              ),
            const SizedBox(height: AppSpacing.xxl),
            const SectionHeader(
              icon: Icons.history_rounded,
              title: CreateStrings.fromPast,
            ),
            const Text(
              CreateStrings.fromPastBody,
              style: AppTextStyles.bodySecondary,
            ),
            const SizedBox(height: AppSpacing.md),
            _PastEvents(copying: _copying, onPick: _copyFrom),
            const SizedBox(height: AppSpacing.xxl),
            const SectionHeader(
              icon: Icons.lightbulb_outline_rounded,
              title: CreateStrings.tips,
            ),
            const _Tips(),
          ],
        ),
      ),
    );
  }
}

/// The primary entry: a large gradient card that starts the wizard.
class _PlanCard extends StatelessWidget {
  const _PlanCard({super.key, required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return PressScale(
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: AppGradients.primary,
          borderRadius: AppRadii.cardRadius,
          boxShadow: AppShadows.button,
        ),
        child: Material(
          type: MaterialType.transparency,
          borderRadius: AppRadii.cardRadius,
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.xl),
              child: Row(
                children: [
                  Container(
                    width: 56,
                    height: 56,
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.2),
                      borderRadius: AppRadii.tileRadius,
                    ),
                    child: const Icon(
                      Icons.add_rounded,
                      color: Colors.white,
                      size: 34,
                    ),
                  ),
                  const SizedBox(width: AppSpacing.lg),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          CreateStrings.planNew,
                          style: AppTextStyles.title.copyWith(
                            color: Colors.white,
                          ),
                        ),
                        const SizedBox(height: AppSpacing.xs),
                        Text(
                          CreateStrings.planNewBody,
                          style: AppTextStyles.bodySecondary.copyWith(
                            color: Colors.white.withValues(alpha: 0.92),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const Icon(Icons.arrow_forward_rounded, color: Colors.white),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The unfinished wizard: its title and step, resume or discard.
class _DraftCard extends StatelessWidget {
  const _DraftCard({
    super.key,
    required this.draft,
    required this.onResume,
    required this.onDiscard,
  });

  final WizardDraft draft;
  final VoidCallback onResume;
  final VoidCallback onDiscard;

  @override
  Widget build(BuildContext context) {
    final title = draft.title.trim();
    return AppCard(
      border: Border.all(color: AppColors.tileOrange.withValues(alpha: 0.6)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              CategoryBadge(category: draft.category, size: 44),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      CreateStrings.draft,
                      style: AppTextStyles.label.copyWith(
                        color: AppColors.tileOrange,
                      ),
                    ),
                    Text(
                      title.isEmpty ? CreateStrings.untitled : title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.title.copyWith(fontSize: 16),
                    ),
                    Text(
                      CreateStrings.draftStep(draft.step),
                      style: AppTextStyles.bodySecondary,
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              TextButton(
                key: const ValueKey('draft-discard'),
                onPressed: onDiscard,
                style: TextButton.styleFrom(foregroundColor: AppColors.error),
                child: const Text(CreateStrings.discard),
              ),
              const SizedBox(width: AppSpacing.sm),
              Flexible(
                child: FilledButton.icon(
                  key: const ValueKey('draft-resume'),
                  onPressed: onResume,
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.accent,
                    shape: const StadiumBorder(),
                  ),
                  icon: const Icon(Icons.play_arrow_rounded),
                  label: const Text(CreateStrings.resume),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ActionCard extends StatelessWidget {
  const _ActionCard({
    super.key,
    required this.icon,
    required this.title,
    required this.body,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String body;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      onTap: onTap,
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: AppColors.accentSoft,
              borderRadius: AppRadii.smallRadius,
            ),
            child: Icon(icon, color: AppColors.accent),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: AppTextStyles.title.copyWith(fontSize: 15)),
                Text(body, style: AppTextStyles.bodySecondary),
              ],
            ),
          ),
          const Icon(Icons.chevron_right_rounded, color: AppColors.accent),
        ],
      ),
    );
  }
}

/// A "Hızlı başlat" template: big icon, title, length and budget.
class _TemplateTile extends StatelessWidget {
  const _TemplateTile({super.key, required this.template, required this.onTap});

  final CreateTemplate template;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      onTap: onTap,
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          CategoryBadge(category: template.category, size: 52),
          const SizedBox(height: AppSpacing.sm),
          Text(
            template.title,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: AppTextStyles.title.copyWith(fontSize: 15),
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            template.description,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: AppTextStyles.label.copyWith(
              color: AppColors.textSecondary,
              fontWeight: FontWeight.w500,
            ),
          ),
          const Spacer(),
          const SizedBox(height: AppSpacing.sm),
          Text(
            CreateStrings.duration(template.duration),
            style: AppTextStyles.label.copyWith(color: AppColors.accent),
          ),
          Text(
            CreateStrings.perPerson(template.budgetPerPerson.format()),
            style: AppTextStyles.label.copyWith(color: AppColors.accent),
          ),
        ],
      ),
    );
  }
}

/// Finished events of mine, newest first.
class _PastEvents extends ConsumerWidget {
  const _PastEvents({required this.copying, required this.onPick});

  final String? copying;
  final void Function(Event event) onPick;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final mine = ref.watch(myEventsProvider);
    final now = ref.watch(clockProvider)();
    return FadeSwitcher(
      child: mine.when(
        skipLoadingOnReload: true,
        loading: () => const SkeletonList(
          key: ValueKey('past-loading'),
          count: 2,
          shrinkWrap: true,
          padding: EdgeInsets.zero,
        ),
        error: (_, _) => EmptyState(
          key: const ValueKey('past-error'),
          icon: Icons.cloud_off_rounded,
          message: CreateStrings.pastError,
          actions: [
            OutlinedButton(
              onPressed: () => ref.invalidate(myEventsProvider),
              child: const Text(CreateStrings.retry),
            ),
          ],
        ),
        data: (all) {
          final past =
              [
                for (final MyEvent e in all)
                  if (e.event.isFinished(now)) e.event,
              ]..sort(
                (a, b) => (b.chosenTime ?? b.createdAt).compareTo(
                  a.chosenTime ?? a.createdAt,
                ),
              );
          if (past.isEmpty) {
            return const EmptyState(
              key: ValueKey('past-empty'),
              icon: Icons.history_rounded,
              message: CreateStrings.noPast,
            );
          }
          return Column(
            key: const ValueKey('past-list'),
            children: [
              for (final event in past) ...[
                EventCard(
                  key: ValueKey('past-${event.id}'),
                  event: event,
                  trailing: copying == event.id
                      ? const SizedBox.square(
                          dimension: 24,
                          child: CircularProgressIndicator(strokeWidth: 2.5),
                        )
                      : const Icon(Icons.copy_rounded, color: AppColors.accent),
                  onTap: () => onPick(event),
                ),
                const SizedBox(height: 10),
              ],
            ],
          );
        },
      ),
    );
  }
}

/// One planning tip at a time (picked by day), with "Sonraki ipucu". No
/// timer: it changes only when tapped.
class _Tips extends ConsumerStatefulWidget {
  const _Tips();

  @override
  ConsumerState<_Tips> createState() => _TipsState();
}

class _TipsState extends ConsumerState<_Tips> {
  late int _index =
      ref.read(clockProvider)().day % CreateStrings.tipList.length;

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const ValueKey('tips'),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: AppRadii.cardRadius,
        boxShadow: AppShadows.soft,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(
                Icons.lightbulb_outline_rounded,
                color: AppColors.tileOrange,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: FadeSwitcher(
                  child: Text(
                    CreateStrings.tipList[_index],
                    key: ValueKey('tip-$_index'),
                    style: AppTextStyles.body,
                  ),
                ),
              ),
            ],
          ),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton(
              onPressed: () => setState(
                () => _index = (_index + 1) % CreateStrings.tipList.length,
              ),
              child: const Text(CreateStrings.nextTip),
            ),
          ),
        ],
      ),
    );
  }
}
