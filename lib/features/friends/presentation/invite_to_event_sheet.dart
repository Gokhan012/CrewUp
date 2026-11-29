import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_spacing.dart';
import '../../../app/theme/app_text_styles.dart';
import '../../../core/formatters.dart';
import '../../../core/widgets/app_sheet.dart';
import '../../../core/widgets/gradient_button.dart';
import '../../../core/widgets/skeleton.dart';
import '../../auth/presentation/auth_providers.dart';
import '../../events/domain/event.dart';
import '../../events/presentation/widgets/event_widgets.dart';
import '../domain/friendship.dart';
import 'friends_providers.dart';
import 'friends_strings.dart';

import 'friend_sheet_parts.dart';

/// "Etkinliğe davet et": pick my events for [friend]; each invite is
/// tried on its own and the result is listed per event.
Future<void> showInviteToEventSheet(
  BuildContext context,
  PublicProfile friend,
) => showAppSheet<void>(
  context: context,
  builder: (_) => InviteToEventSheet(friend: friend),
);

class InviteToEventSheet extends ConsumerStatefulWidget {
  const InviteToEventSheet({super.key, required this.friend});

  final PublicProfile friend;

  @override
  ConsumerState<InviteToEventSheet> createState() => _InviteToEventSheetState();
}

class _InviteToEventSheetState extends ConsumerState<InviteToEventSheet> {
  late final Future<List<Event>> _events = () {
    final me = ref.read(currentUserProvider)?.id ?? '';
    return ref
        .read(friendRepositoryProvider)
        .invitableEvents(widget.friend.id, userId: me);
  }();
  final _chosen = <String>{};
  bool _busy = false;

  /// After sending: (title, error text or null) per event.
  List<(String, String?)>? _results;

  Future<void> _invite(List<Event> events) async {
    final me = ref.read(currentUserProvider)?.id;
    if (me == null || _busy || _chosen.isEmpty) return;
    setState(() => _busy = true);
    final repo = ref.read(friendRepositoryProvider);
    final results = <(String, String?)>[];
    for (final event in events.where((e) => _chosen.contains(e.id))) {
      try {
        await repo.inviteToEvent(event.id, [widget.friend.id], userId: me);
        results.add((event.title, null));
      } catch (error) {
        results.add((event.title, friendFailureText(error)));
      }
    }
    if (mounted) {
      setState(() {
        _busy = false;
        _results = results;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final results = _results;
    return FutureBuilder<List<Event>>(
      future: _events,
      builder: (context, snapshot) {
        final events = snapshot.data;
        return friendSheetBody([
          const SheetTitle(FriendsStrings.inviteTitle),
          Text(
            FriendsStrings.inviteBody(widget.friend.firstName),
            style: AppTextStyles.bodySecondary,
          ),
          const SizedBox(height: AppSpacing.md),
          if (results != null) ...[
            for (final (title, error) in results)
              ListTile(
                key: ValueKey('invite-result-$title'),
                contentPadding: EdgeInsets.zero,
                leading: Icon(
                  error == null
                      ? Icons.check_circle_rounded
                      : Icons.error_outline_rounded,
                  color: error == null ? AppColors.tileGreen : AppColors.error,
                ),
                title: Text(
                  error == null
                      ? FriendsStrings.invitedTo(title)
                      : FriendsStrings.inviteFailed(title, error),
                ),
              ),
            const SizedBox(height: AppSpacing.md),
            OutlinedButton(
              onPressed: () => Navigator.pop(context),
              child: const Text(FriendsStrings.close),
            ),
          ] else if (snapshot.hasError) ...[
            Text(
              friendFailureText(snapshot.error!),
              style: AppTextStyles.bodySecondary,
            ),
          ] else if (events == null)
            const SkeletonList(
              count: 2,
              shrinkWrap: true,
              padding: EdgeInsets.zero,
            )
          else if (events.isEmpty)
            const Text(
              FriendsStrings.noInvitable,
              key: ValueKey('invite-none'),
              style: AppTextStyles.bodySecondary,
            )
          else ...[
            for (final event in events)
              CheckboxListTile(
                key: ValueKey('invite-event-${event.id}'),
                value: _chosen.contains(event.id),
                onChanged: (on) => setState(
                  () => on == true
                      ? _chosen.add(event.id)
                      : _chosen.remove(event.id),
                ),
                contentPadding: EdgeInsets.zero,
                secondary: CategoryBadge(category: event.category, size: 40),
                title: Text(
                  event.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                subtitle: Text(
                  event.chosenTime == null
                      ? eventTimeLabel(event)
                      : formatEventTime(event.chosenTime!),
                ),
              ),
            const SizedBox(height: AppSpacing.lg),
            GradientButton(
              key: const ValueKey('invite-send'),
              label: FriendsStrings.inviteButton(_chosen.length),
              showArrow: false,
              isLoading: _busy,
              onPressed: _chosen.isEmpty ? null : () => _invite(events),
            ),
          ],
        ]);
      },
    );
  }
}
