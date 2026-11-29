import '../../../core/widgets/snack.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/theme/app_spacing.dart';
import '../../../core/widgets/skeleton.dart';
import '../../../app/routes.dart';
import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_radii.dart';
import '../../../app/theme/app_text_styles.dart';
import '../../../core/clock.dart';
import '../../../core/logging/app_logger.dart';
import '../../../core/relative_time.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/fade_switcher.dart';
import '../../album/presentation/album_providers.dart';
import '../../album/presentation/photo_viewer_screen.dart';
import '../../auth/presentation/auth_providers.dart';
import '../../events/presentation/events_providers.dart';
import '../domain/app_notification.dart';
import 'notification_strings.dart';
import 'notification_text.dart';
import 'notifications_providers.dart';

class NotificationsScreen extends ConsumerStatefulWidget {
  const NotificationsScreen({super.key});

  @override
  ConsumerState<NotificationsScreen> createState() =>
      _NotificationsScreenState();
}

class _NotificationsScreenState extends ConsumerState<NotificationsScreen> {
  /// Null: Tümü.
  NotificationGroup? _group;

  static const _tag = 'NOTIFICATIONS';

  /// Swiped away; hidden at once while the delete is in flight.
  final _dismissed = <String>{};

  String get _userId => ref.read(currentUserProvider)?.id ?? '';

  Future<void> _markAllRead() async {
    try {
      await ref
          .read(notificationRepositoryProvider)
          .markAllRead(userId: _userId);
    } catch (error, stack) {
      // Nothing was changed on screen; the list stays unread.
      AppLogger.error(_tag, 'notifications.markAllRead', error, stack);
      if (mounted) showMessage(context, NotificationStrings.actionFailed);
    }
  }

  Future<void> _delete(AppNotification n) async {
    try {
      await ref
          .read(notificationRepositoryProvider)
          .delete(n.id, userId: _userId);
      if (mounted) showMessage(context, NotificationStrings.deleted);
    } catch (error, stack) {
      AppLogger.error(_tag, 'notifications.delete', error, stack);
      if (!mounted) return;
      // Undo the optimistic swipe: the notification comes back.
      setState(() => _dismissed.remove(n.id));
      showMessage(context, NotificationStrings.actionFailed);
    }
  }

  /// Marks [n] read and opens what it is about, if I can still see it.
  Future<void> _open(AppNotification n) async {
    final userId = _userId;
    final messenger = ScaffoldMessenger.of(context);
    final router = GoRouter.of(context);
    // Kept alive by build(): my events (with membership) and their photos.
    final myPhotos = ref.read(myPhotosProvider).value ?? const [];
    final event = (ref.read(myEventsProvider).value ?? const [])
        .where((e) => e.event.id == n.eventId)
        .firstOrNull
        ?.event;
    try {
      await ref
          .read(notificationRepositoryProvider)
          .markRead(n.id, userId: userId);
    } catch (error, stack) {
      // Opening still works; the notification just stays unread.
      AppLogger.error(_tag, 'notifications.markRead', error, stack);
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(content: Text(NotificationStrings.actionFailed)),
        );
    }
    if (event == null) {
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(content: Text(NotificationStrings.noAccess)),
        );
      return;
    }
    final id = n.eventId;
    switch (n.type) {
      case NotificationType.memberJoined || NotificationType.rsvpChanged:
        router.push(AppRoutes.event(id));
      case NotificationType.eventFinished:
        final now = ref.read(clockProvider)();
        router.push(
          event.isFinished(now)
              ? AppRoutes.eventMemoryStories(id)
              : AppRoutes.event(id),
        );
      case NotificationType.timeChosen || NotificationType.timeCleared:
        router.push(AppRoutes.eventPoll(id));
      case NotificationType.taskClaimed:
        router.push(AppRoutes.eventTasks(id));
      case NotificationType.expenseAdded:
        router.push(AppRoutes.eventExpenses(id));
      case NotificationType.settlementRecorded:
        router.push(AppRoutes.eventExpenses(id, tab: 2));
      case NotificationType.photosAdded:
        final ids = (n.text(NotificationParams.photoIds) ?? '')
            .split(',')
            .where((p) => p.isNotEmpty)
            .toList();
        final existing = [
          for (final pid in ids)
            if (myPhotos.any((p) => p.id == pid)) pid,
        ];
        router.push(
          existing.isEmpty
              ? AppRoutes.eventAlbum(id)
              : AppRoutes.eventViewer(id),
          extra: existing.isEmpty ? null : PhotoViewerArgs(photoIds: existing),
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final all = ref.watch(myNotificationsProvider);
    final now = ref.watch(clockProvider)();
    // Read when a row is opened.
    ref.watch(myEventsProvider);
    ref.watch(myPhotosProvider);
    final shown = (all.value ?? const <AppNotification>[])
        .where((n) => !_dismissed.contains(n.id))
        .where((n) => _group == null || n.type.group == _group)
        .toList();
    final hasUnread = (all.value ?? const []).any((n) => !n.isRead);

    return Scaffold(
      appBar: AppBar(
        title: const Text(NotificationStrings.title),
        actions: [
          IconButton(
            tooltip: NotificationStrings.markAllRead,
            icon: const Icon(Icons.done_all_rounded),
            onPressed: hasUnread ? _markAllRead : null,
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // One scrollable row of chips, as in 05-bildirimler.png (a Wrap
          // broke into two lines on narrow screens / large text).
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 8),
            child: Row(
              children: [
                for (final (group, label, icon) in const [
                  (
                    null,
                    NotificationStrings.all,
                    Icons.notifications_none_rounded,
                  ),
                  (
                    NotificationGroup.events,
                    NotificationStrings.events,
                    Icons.calendar_month_outlined,
                  ),
                  (
                    NotificationGroup.memories,
                    NotificationStrings.memories,
                    Icons.photo_outlined,
                  ),
                ])
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      avatar: Icon(
                        icon,
                        size: 18,
                        color: _group == group
                            ? Colors.white
                            : AppColors.textPrimary,
                      ),
                      label: Text(label),
                      selected: _group == group,
                      showCheckmark: false,
                      selectedColor: AppColors.accent,
                      labelStyle: AppTextStyles.label.copyWith(
                        fontSize: 13,
                        color: _group == group
                            ? Colors.white
                            : AppColors.textPrimary,
                      ),
                      onSelected: (_) => setState(() => _group = group),
                    ),
                  ),
              ],
            ),
          ),
          Expanded(
            child: FadeSwitcher(
              child: all.hasError && !all.hasValue
                  ? Padding(
                      key: const ValueKey('notifications-error'),
                      padding: const EdgeInsets.all(20),
                      child: Align(
                        alignment: Alignment.topCenter,
                        child: EmptyState(
                          icon: Icons.cloud_off_rounded,
                          message: NotificationStrings.loadError,
                          actions: [
                            OutlinedButton(
                              onPressed: () =>
                                  ref.invalidate(myNotificationsProvider),
                              child: const Text(NotificationStrings.retry),
                            ),
                          ],
                        ),
                      ),
                    )
                  : !all.hasValue
                  ? const SkeletonList(
                      key: ValueKey('notifications-loading'),
                      count: 5,
                    )
                  : shown.isEmpty
                  ? Padding(
                      key: ValueKey('notifications-empty-$_group'),
                      padding: const EdgeInsets.all(20),
                      child: Align(
                        alignment: Alignment.topCenter,
                        child: EmptyState(
                          icon: Icons.notifications_off_outlined,
                          message: NotificationStrings.empty(_group),
                        ),
                      ),
                    )
                  : _List(
                      // Day headers and notifications as one lazy list.
                      items: [
                        for (final (day, list) in groupByDay(shown, now)) ...[
                          day,
                          ...list,
                        ],
                      ],
                      row: (n) => Dismissible(
                        key: ValueKey('notification-${n.id}'),
                        direction: DismissDirection.endToStart,
                        background: Container(
                          alignment: Alignment.centerRight,
                          padding: const EdgeInsets.only(right: 20),
                          decoration: BoxDecoration(
                            color: AppColors.error,
                            borderRadius: AppRadii.cardRadius,
                          ),
                          child: const Icon(
                            Icons.delete_outline_rounded,
                            color: Colors.white,
                          ),
                        ),
                        onDismissed: (_) {
                          setState(() => _dismissed.add(n.id));
                          _delete(n);
                        },
                        child: _Row(notification: n, onTap: () => _open(n)),
                      ),
                    ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Icon and its tile color per notification type.
(IconData, Color) _iconOf(NotificationType type) => switch (type) {
  NotificationType.photosAdded => (Icons.photo_outlined, AppColors.tilePurple),
  NotificationType.settlementRecorded => (
    Icons.check_circle_outline_rounded,
    AppColors.tileGreen,
  ),
  NotificationType.expenseAdded => (Icons.paid_outlined, AppColors.tileOrange),
  _ => (Icons.calendar_month_outlined, AppColors.tileBlue),
};

class _Row extends ConsumerWidget {
  const _Row({required this.notification, required this.onTap});

  final AppNotification notification;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final n = notification;
    final userId =
        ref.watch(currentUserProvider.select((user) => user?.id)) ?? '';
    final now = ref.watch(clockProvider)();
    // The event may be gone (deleted, or I left); the row stays readable.
    final eventTitle = ref.watch(eventProvider(n.eventId)).value?.title ?? '';
    final actor = n.actorId == null
        ? ''
        : ref.watch(profileProvider(n.actorId!)).value?.firstName ?? '';
    final (icon, color) = _iconOf(n.type);
    final segments = notificationText(
      n,
      eventTitle: eventTitle,
      actorName: actor,
      recipientId: userId,
    );

    return InkWell(
      onTap: onTap,
      borderRadius: AppRadii.tileRadius,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: const BoxDecoration(
          border: Border(bottom: BorderSide(color: AppColors.border)),
        ),
        child: Row(
          children: [
            SizedBox(
              width: 16,
              child: n.isRead
                  ? null
                  : Container(
                      key: ValueKey('unread-${n.id}'),
                      width: 9,
                      height: 9,
                      decoration: const BoxDecoration(
                        color: AppColors.accent,
                        shape: BoxShape.circle,
                      ),
                    ),
            ),
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.14),
                shape: BoxShape.circle,
              ),
              child: Icon(icon, color: color),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text.rich(
                    TextSpan(
                      children: [
                        for (final s in segments)
                          TextSpan(
                            text: s.text,
                            style: s.bold
                                ? const TextStyle(fontWeight: FontWeight.w800)
                                : null,
                          ),
                      ],
                    ),
                    style: AppTextStyles.body,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    relativeTime(n.createdAt, now),
                    style: AppTextStyles.bodySecondary,
                  ),
                ],
              ),
            ),
            const Icon(
              Icons.chevron_right_rounded,
              color: AppColors.textSecondary,
            ),
          ],
        ),
      ),
    );
  }
}

/// The notification list, built lazily: [items] holds day headers
/// ([NotificationDay]) and the notifications under them, in order.
class _List extends StatelessWidget {
  const _List({required this.items, required this.row});

  final List<Object> items;
  final Widget Function(AppNotification notification) row;

  @override
  Widget build(BuildContext context) => ListView.builder(
    key: const ValueKey('notifications-list'),
    padding: EdgeInsets.fromLTRB(20, 0, 20, AppSpacing.scrollBottom(context)),
    itemCount: items.length,
    itemBuilder: (context, i) => switch (items[i]) {
      final NotificationDay day => Padding(
        padding: const EdgeInsets.only(top: 12, bottom: 4),
        child: Text(
          NotificationStrings.day(day),
          key: ValueKey('day-${day.name}'),
          style: AppTextStyles.title,
        ),
      ),
      final AppNotification n => row(n),
      _ => const SizedBox.shrink(),
    },
  );
}
