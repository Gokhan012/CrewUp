import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/routes.dart';
import '../../../app/theme/app_spacing.dart';
import '../../../app/theme/app_text_styles.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/gradient_button.dart';
import '../../../core/widgets/skeleton.dart';
import '../../friends/presentation/friend_group_sheets.dart';
import '../../friends/presentation/friends_providers.dart';
import 'create_strings.dart';

/// Multi-select of my friends; pops with the chosen ids.
class FriendPickerSheet extends ConsumerStatefulWidget {
  const FriendPickerSheet({super.key});

  @override
  ConsumerState<FriendPickerSheet> createState() => _FriendPickerSheetState();
}

class _FriendPickerSheetState extends ConsumerState<FriendPickerSheet> {
  final _chosen = <String>{};

  @override
  Widget build(BuildContext context) {
    final overview = ref.watch(friendsOverviewProvider);
    final friends = overview.value?.friends ?? const [];
    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.8,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Padding(
              padding: EdgeInsets.fromLTRB(20, 0, 20, 8),
              child: Text(
                CreateStrings.pickFriends,
                style: AppTextStyles.title,
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.screen,
              ),
              child: GroupQuickPick(
                onPick: (ids) => setState(() => _chosen.addAll(ids)),
              ),
            ),
            Flexible(
              child: !overview.hasValue
                  ? const SkeletonList(count: 3, shrinkWrap: true)
                  : friends.isEmpty
                  ? Padding(
                      padding: const EdgeInsets.all(20),
                      child: EmptyState(
                        icon: Icons.group_outlined,
                        message: CreateStrings.noFriends,
                        actions: [
                          OutlinedButton(
                            onPressed: () {
                              Navigator.pop(context);
                              context.go(AppRoutes.friends);
                            },
                            child: const Text(CreateStrings.toFriends),
                          ),
                        ],
                      ),
                    )
                  : ListView(
                      shrinkWrap: true,
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      children: [
                        for (final f in friends)
                          CheckboxListTile(
                            key: ValueKey('pick-friend-${f.profile.id}'),
                            value: _chosen.contains(f.profile.id),
                            onChanged: (on) => setState(
                              () => on == true
                                  ? _chosen.add(f.profile.id)
                                  : _chosen.remove(f.profile.id),
                            ),
                            title: Text(f.profile.fullName),
                          ),
                      ],
                    ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
              child: GradientButton(
                label: CreateStrings.continueWith(_chosen.length),
                showArrow: false,
                onPressed: _chosen.isEmpty
                    ? null
                    : () => Navigator.pop(context, _chosen.toList()),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
