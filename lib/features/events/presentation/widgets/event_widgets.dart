import '../../../../core/widgets/snack.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_radii.dart';
import '../../../../app/theme/app_text_styles.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../core/formatters.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/trailing_row.dart';
import '../../../../core/widgets/user_avatar.dart';
import '../../../auth/presentation/auth_providers.dart';
import '../../domain/event.dart';
import '../../domain/event_failure.dart';
import '../../domain/event_member.dart';
import '../event_styles.dart';
import '../events_providers.dart';
import '../events_strings.dart';

/// Shows an event error as a snack bar. Never shows raw exception text.
void showEventError(BuildContext context, Object error) {
  final failure = error is EventFailure ? error : UnknownEventFailure(error);
  showFailureMessage(
    context,
    EventsStrings.failure(failure),
    unknown: failure is UnknownEventFailure,
  );
}

/// "20 Eyl, Cmt • 11:00", "Tarih oylanıyor" or "Tamamlandı".
String eventTimeLabel(Event event) {
  final time = event.chosenTime;
  if (time != null) return formatEventTime(time);
  return event.status == EventStatus.finished
      ? EventsStrings.finished
      : EventsStrings.timeBeingVoted;
}

/// Rounded square in the category color with the category icon.
class CategoryBadge extends StatelessWidget {
  const CategoryBadge({super.key, required this.category, this.size = 56});

  final EventCategory category;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: category.color,
        borderRadius: AppRadii.tileRadius,
      ),
      child: Icon(category.icon, color: Colors.white, size: size * 0.5),
    );
  }
}

/// Small pill with the RSVP status.
class RsvpChip extends StatelessWidget {
  const RsvpChip({super.key, required this.rsvp});

  final Rsvp rsvp;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: rsvp.color.withValues(alpha: 0.12),
        borderRadius: AppRadii.pillRadius,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(rsvp.icon, size: 14, color: rsvp.color),
          const SizedBox(width: 4),
          Text(
            EventsStrings.rsvpStatus(rsvp),
            style: AppTextStyles.label.copyWith(color: rsvp.color),
          ),
        ],
      ),
    );
  }
}

/// Icon + text line (date, place) inside cards.
class IconLine extends StatelessWidget {
  const IconLine({
    super.key,
    required this.icon,
    required this.text,
    this.color = AppColors.textSecondary,
    this.maxLines = 1,
  });

  final IconData icon;
  final String text;
  final Color color;
  final int maxLines;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: maxLines == 1
          ? CrossAxisAlignment.center
          : CrossAxisAlignment.start,
      children: [
        Padding(
          // Centers the icon on the first line when the text wraps.
          padding: EdgeInsets.only(top: maxLines == 1 ? 0 : 2),
          child: Icon(icon, size: 16, color: color),
        ),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            text,
            maxLines: maxLines,
            overflow: TextOverflow.ellipsis,
            style: AppTextStyles.bodySecondary.copyWith(color: color),
          ),
        ),
      ],
    );
  }
}

/// White rounded card for an event: category badge, title, time, place and
/// an optional trailing widget.
class EventCard extends StatelessWidget {
  TextSpan _title() {
    final range = titleHighlight;
    final title = event.title;
    if (range == null || range.$1 < 0 || range.$2 > title.length) {
      return TextSpan(text: title);
    }
    return TextSpan(
      children: [
        TextSpan(text: title.substring(0, range.$1)),
        TextSpan(
          text: title.substring(range.$1, range.$2),
          style: const TextStyle(
            color: AppColors.accent,
            backgroundColor: AppColors.accentSoft,
          ),
        ),
        TextSpan(text: title.substring(range.$2)),
      ],
    );
  }

  const EventCard({
    super.key,
    required this.event,
    required this.onTap,
    this.trailing,
    this.footer,
    this.titleHighlight,
    this.heroTag,
  });

  final Event event;
  final VoidCallback onTap;
  final Widget? trailing;
  final Widget? footer;

  /// Part of the title to emphasize (start, end), e.g. a search match.
  final (int, int)? titleHighlight;

  /// Hero tag of the category badge ([eventHeroTag]); null for none.
  final String? heroTag;

  @override
  Widget build(BuildContext context) {
    final heroTag = this.heroTag;
    final badge = CategoryBadge(category: event.category);
    return AppCard(
      onTap: onTap,
      child: Column(
        children: [
          Row(
            children: [
              heroTag == null
                  ? badge
                  : CategoryHero(tag: heroTag, child: badge),
              const SizedBox(width: 14),
              Expanded(
                child: TrailingRow(
                  main: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text.rich(
                        _title(),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTextStyles.title.copyWith(fontSize: 16),
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      IconLine(
                        icon: Icons.calendar_today_outlined,
                        text: eventTimeLabel(event),
                      ),
                      if (event.location != null) ...[
                        const SizedBox(height: AppSpacing.xxs),
                        IconLine(
                          icon: Icons.place_outlined,
                          text: event.location!,
                        ),
                      ],
                    ],
                  ),
                  trailing: trailing,
                  // Narrow screen / large text: the chip or avatars go
                  // under the title instead of squeezing it.
                  wrapBelow: 200,
                ),
              ),
            ],
          ),
          if (footer != null) ...[
            const SizedBox(height: AppSpacing.sm),
            footer!,
          ],
        ],
      ),
    );
  }
}

/// The event's category badge flying from a list card to the event
/// detail header. Tags are unique per list section
/// ([eventHeroTag]), so the same event in two sections never clashes.
class CategoryHero extends StatelessWidget {
  const CategoryHero({super.key, required this.tag, required this.child});

  final String tag;
  final Widget child;

  @override
  Widget build(BuildContext context) => Hero(
    tag: tag,
    // Both ends are rounded squares of the same size; the flight shows a
    // cross-fade between them instead of stretching one into the other.
    flightShuttleBuilder: (_, animation, direction, fromContext, toContext) {
      final from = (fromContext.widget as Hero).child;
      final to = (toContext.widget as Hero).child;
      return Stack(
        fit: StackFit.expand,
        children: [
          FadeTransition(opacity: ReverseAnimation(animation), child: from),
          FadeTransition(opacity: animation, child: to),
        ],
      );
    },
    child: child,
  );
}

/// Hero tag of an event's category badge in a list [section] ("home",
/// "events", "search", ...).
String eventHeroTag(String section, String eventId) =>
    'event-card-$section-$eventId';

/// Display name of a user, resolved from their profile.
class UserName extends ConsumerWidget {
  const UserName(this.userId, {super.key, this.style});

  final String userId;
  final TextStyle? style;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final name = ref.watch(profileProvider(userId)).value?.fullName ?? '';
    return Text(
      name,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: style,
    );
  }
}

/// Avatar of a user, resolved from their profile.
class MemberAvatar extends ConsumerWidget {
  const MemberAvatar(
    this.userId, {
    super.key,
    this.size = 40,
    this.border = false,
  });

  final String userId;
  final double size;
  final bool border;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(profileProvider(userId)).value;
    return UserAvatar(
      userId: userId,
      name: profile?.fullName ?? '',
      avatarUrl: profile?.avatarUrl,
      size: size,
      border: border,
    );
  }
}

/// Up to three overlapping avatars of the members who said yes, plus "+N".
class AttendeeAvatars extends ConsumerWidget {
  const AttendeeAvatars({super.key, required this.eventId});

  final String eventId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final members = ref.watch(eventMembersProvider(eventId)).value ?? const [];
    return AvatarStack(
      userIds: [
        for (final m in members)
          if (m.rsvp == Rsvp.yes) m.userId,
      ],
      max: 3,
    );
  }
}

/// Up to [max] overlapping member avatars, plus "+N" for the rest.
class AvatarStack extends StatelessWidget {
  const AvatarStack({super.key, required this.userIds, required this.max});

  final List<String> userIds;
  final int max;

  static const _size = 30.0;
  static const _step = 23.0;

  @override
  Widget build(BuildContext context) {
    if (userIds.isEmpty) return const SizedBox.shrink();
    final shown = userIds.take(max).toList();
    final extra = userIds.length - shown.length;
    final count = shown.length + (extra > 0 ? 1 : 0);
    return SizedBox(
      width: _size + _step * (count - 1),
      height: _size,
      child: Stack(
        children: [
          for (final (i, userId) in shown.indexed)
            Positioned(
              left: i * _step,
              child: MemberAvatar(userId, size: _size, border: true),
            ),
          if (extra > 0)
            Positioned(
              left: shown.length * _step,
              child: Container(
                width: _size,
                height: _size,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: AppColors.accentSoft,
                  shape: BoxShape.circle,
                  border: Border.all(color: AppColors.card, width: 2),
                ),
                child: Text(
                  '+$extra',
                  style: AppTextStyles.label.copyWith(color: AppColors.accent),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
