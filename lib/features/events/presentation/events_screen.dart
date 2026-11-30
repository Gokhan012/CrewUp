import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/routes.dart';
import '../../../app/theme/app_colors.dart';
import '../../../core/widgets/app_header.dart';
import '../../../core/clock.dart';
import '../../../app/theme/app_spacing.dart';
import '../../../core/widgets/async_value_view.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/gradient_button.dart';
import '../domain/event.dart';
import '../domain/event_member.dart';
import 'events_providers.dart';
import 'events_strings.dart';
import '../../profile/presentation/widgets/profile_action.dart';
import 'widgets/event_widgets.dart';

/// "Etkinlikler" tab: all my events with filter chips.
class EventsScreen extends ConsumerStatefulWidget {
  const EventsScreen({super.key});

  @override
  ConsumerState<EventsScreen> createState() => _EventsScreenState();
}

class _EventsScreenState extends ConsumerState<EventsScreen> {
  static String _label(EventsFilter filter) => switch (filter) {
    EventsFilter.all => EventsStrings.filterAll,
    EventsFilter.owned => EventsStrings.filterOwned,
    EventsFilter.joined => EventsStrings.filterJoined,
  };

  /// Planned before finished (effective status), then upcoming order.
  static int Function(MyEvent, MyEvent) _compare(DateTime now) => (a, b) {
    final byStatus = a.event
        .effectiveStatus(now)
        .index
        .compareTo(b.event.effectiveStatus(now).index);
    return byStatus != 0 ? byStatus : compareByUpcoming(a.event, b.event);
  };

  @override
  Widget build(BuildContext context) {
    final events = ref.watch(myEventsProvider);
    final filter = ref.watch(eventsFilterProvider);
    // Too narrow for the title, the button's label and the avatar.
    final narrow =
        MediaQuery.sizeOf(context).width /
            MediaQuery.textScalerOf(context).scale(1) <
        350;
    return Scaffold(
      appBar: AppHeader.title(
        EventsStrings.eventsTitle,
        actions: [
          if (narrow)
            HeaderAction(
              icon: Icons.vpn_key_outlined,
              tooltip: EventsStrings.joinTitle,
              onTap: () => context.push(AppRoutes.joinEvent),
            )
          else
            TextButton.icon(
              onPressed: () => context.push(AppRoutes.joinEvent),
              style: TextButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
              ),
              icon: const Icon(Icons.vpn_key_outlined),
              label: const Text(EventsStrings.joinTitle),
            ),
          const ProfileAction(),
        ],
      ).asAppBar(),
      body: AsyncValueView(
        value: events,
        errorMessage: EventsStrings.loadError,
        onRetry: () => ref.invalidate(myEventsProvider),
        data: (all) {
          if (all.isEmpty) return const _Empty();
          final shown =
              all
                  .where(
                    (e) => switch (filter) {
                      EventsFilter.all => true,
                      EventsFilter.owned => e.membership.isOwner,
                      EventsFilter.joined => !e.membership.isOwner,
                    },
                  )
                  .toList()
                ..sort(_compare(ref.watch(clockProvider)()));
          // Built lazily: the list can get long.
          return ListView.builder(
            key: const PageStorageKey('events-list'),
            padding: EdgeInsets.fromLTRB(
              AppSpacing.screen,
              AppSpacing.xs,
              AppSpacing.screen,
              AppSpacing.scrollBottom(context),
            ),
            itemCount: 1 + (shown.isEmpty ? 1 : shown.length),
            itemBuilder: (context, i) {
              if (i == 0) {
                return Padding(
                  padding: const EdgeInsets.only(bottom: AppSpacing.lg),
                  child: Wrap(
                    spacing: AppSpacing.sm,
                    children: [
                      for (final f in EventsFilter.values)
                        ChoiceChip(
                          label: Text(_label(f)),
                          selected: filter == f,
                          showCheckmark: false,
                          onSelected: (_) =>
                              ref.read(eventsFilterProvider.notifier).show(f),
                        ),
                    ],
                  ),
                );
              }
              if (shown.isEmpty) {
                return const EmptyState(
                  icon: Icons.filter_alt_off_outlined,
                  message: EventsStrings.emptyFilter,
                );
              }
              final item = shown[i - 1];
              final tag = eventHeroTag('events', item.event.id);
              return Padding(
                padding: const EdgeInsets.only(bottom: AppSpacing.md),
                child: EventCard(
                  key: ValueKey(item.event.id),
                  event: item.event,
                  heroTag: tag,
                  onTap: () =>
                      context.push(AppRoutes.event(item.event.id), extra: tag),
                  trailing: RsvpChip(rsvp: item.membership.rsvp),
                ),
              );
            },
          );
        },
      ),
    );
  }
}

class _Empty extends StatelessWidget {
  const _Empty();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: AppSpacing.screenPadding,
      child: EmptyState(
        icon: Icons.event_note_outlined,
        title: EventsStrings.emptyTitle,
        message: EventsStrings.emptyBody,
        actions: [
          GradientButton(
            label: EventsStrings.createEvent,
            showArrow: false,
            onPressed: () => context.push(AppRoutes.createEvent),
          ),
          OutlinedButton.icon(
            onPressed: () => context.push(AppRoutes.joinEvent),
            icon: const Icon(Icons.vpn_key_outlined, color: AppColors.accent),
            label: const Text(EventsStrings.joinTitle),
          ),
        ],
      ),
    );
  }
}
