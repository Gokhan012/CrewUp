import '../../../core/widgets/snack.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_spacing.dart';
import '../../../app/theme/app_text_styles.dart';
import '../../../core/widgets/app_sheet.dart';
import '../../../core/widgets/confirm_dialog.dart';
import '../../../core/widgets/gradient_button.dart';
import '../../../core/widgets/user_avatar.dart';
import '../../auth/presentation/auth_providers.dart';
import '../domain/friend.dart';
import '../domain/friend_groups.dart';
import '../domain/friendship.dart';
import 'friend_widgets.dart';
import 'friends_providers.dart';
import 'friends_strings.dart';

import 'friend_sheet_parts.dart';

/// Creates ([group] null) or edits a group: name, members, delete.
Future<void> showGroupEditor(BuildContext context, {FriendGroup? group}) =>
    showAppSheet<void>(
      context: context,
      builder: (_) => GroupEditorSheet(group: group),
    );

class GroupEditorSheet extends ConsumerStatefulWidget {
  const GroupEditorSheet({super.key, this.group});

  final FriendGroup? group;

  @override
  ConsumerState<GroupEditorSheet> createState() => _GroupEditorSheetState();
}

class _GroupEditorSheetState extends ConsumerState<GroupEditorSheet> {
  late final _name = TextEditingController(text: widget.group?.name);
  late final Set<String> _members = {...?widget.group?.memberIds};
  String? _error;
  bool _busy = false;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final me = ref.read(currentUserProvider)?.id;
    if (me == null || _busy) return;
    if (FriendGroup.validName(_name.text) == null) {
      setState(() => _error = FriendsStrings.failure(const GroupNameInvalid()));
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    final repo = ref.read(friendRepositoryProvider);
    final group = widget.group;
    try {
      if (group == null) {
        await repo.createGroup(_name.text, _members.toList(), userId: me);
      } else {
        await repo.renameGroup(group.id, _name.text, userId: me);
        await repo.setGroupMembers(group.id, _members.toList(), userId: me);
      }
      if (!mounted) return;
      Navigator.pop(context);
      showMessage(context, FriendsStrings.groupSaved);
    } catch (error) {
      if (mounted) setState(() => _error = friendFailureText(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _delete() async {
    final group = widget.group!;
    final ok = await showConfirmDialog(
      context,
      title: FriendsStrings.deleteGroupTitle(group.name),
      body: FriendsStrings.deleteGroupBody,
      action: FriendsStrings.delete,
      cancel: FriendsStrings.confirmCancel,
    );
    if (!ok || !mounted) return;
    final done = await runFriendAction(
      context,
      ref,
      (repo, me) => repo.deleteGroup(group.id, userId: me),
      success: FriendsStrings.groupDeleted,
    );
    if (done && mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final friends =
        ref.watch(friendsOverviewProvider).value?.friends ?? const <Friend>[];
    final full = _members.length >= FriendGroup.maxMembers;
    return friendSheetBody([
      SheetTitle(
        widget.group == null
            ? FriendsStrings.newGroup
            : FriendsStrings.editGroup,
      ),
      TextField(
        key: const ValueKey('group-name'),
        controller: _name,
        maxLength: FriendGroup.nameMax,
        textCapitalization: TextCapitalization.sentences,
        decoration: InputDecoration(
          labelText: FriendsStrings.groupName,
          hintText: FriendsStrings.groupNameHint,
          errorText: _error,
          errorMaxLines: 3,
        ),
      ),
      const FriendSheetLabel(FriendsStrings.groupMembers),
      Text(
        FriendsStrings.membersChosen(_members.length),
        style: AppTextStyles.bodySecondary,
      ),
      for (final f in friends)
        CheckboxListTile(
          key: ValueKey('group-member-${f.profile.id}'),
          value: _members.contains(f.profile.id),
          onChanged: !_members.contains(f.profile.id) && full
              ? null
              : (on) => setState(
                  () => on == true
                      ? _members.add(f.profile.id)
                      : _members.remove(f.profile.id),
                ),
          contentPadding: EdgeInsets.zero,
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
      const SizedBox(height: AppSpacing.lg),
      GradientButton(
        key: const ValueKey('group-save'),
        label: FriendsStrings.save,
        showArrow: false,
        isLoading: _busy,
        onPressed: _save,
      ),
      if (widget.group != null) ...[
        const SizedBox(height: AppSpacing.sm),
        TextButton.icon(
          key: const ValueKey('group-delete'),
          onPressed: _busy ? null : _delete,
          style: TextButton.styleFrom(foregroundColor: AppColors.error),
          icon: const Icon(Icons.delete_outline_rounded),
          label: const Text(FriendsStrings.deleteGroup),
        ),
      ],
    ]);
  }
}

/// "Gruba göre seç": one chip per group; tapping selects all of its
/// members at once (through [onPick]). Nothing without groups.
class GroupQuickPick extends ConsumerWidget {
  const GroupQuickPick({super.key, required this.onPick});

  final void Function(List<String> memberIds) onPick;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final groups =
        ref.watch(friendsOverviewProvider).value?.groups ??
        const <FriendGroup>[];
    if (groups.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(FriendsStrings.pickByGroup, style: AppTextStyles.label),
          const SizedBox(height: AppSpacing.xs),
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.sm,
            children: [
              for (final g in groups)
                ActionChip(
                  key: ValueKey('pick-group-${g.id}'),
                  avatar: const Icon(Icons.groups_2_outlined, size: 18),
                  label: Text(
                    '${g.name} (${g.memberIds.length})',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  onPressed: () => onPick(g.memberIds),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
