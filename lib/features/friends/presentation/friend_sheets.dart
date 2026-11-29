import '../../../core/widgets/snack.dart';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_radii.dart';
import '../../../app/theme/app_spacing.dart';
import '../../../app/theme/app_text_styles.dart';
import '../../../core/share.dart';
import '../../../core/widgets/app_sheet.dart';
import '../../../core/widgets/gradient_button.dart';
import '../../../core/widgets/skeleton.dart';
import '../../auth/presentation/auth_providers.dart';
import '../domain/friend.dart';
import '../domain/friend_groups.dart';
import 'friend_widgets.dart';
import 'friends_providers.dart';
import 'friends_strings.dart';

import 'friend_sheet_parts.dart';

/// "Arkadaş ekle": search by name, the friend code (mine to share, theirs
/// to type) and an invitation to the app.
Future<void> showAddFriendSheet(BuildContext context) => showAppSheet<void>(
  context: context,
  builder: (_) => const AddFriendSheet(),
);

class AddFriendSheet extends ConsumerStatefulWidget {
  const AddFriendSheet({super.key});

  @override
  ConsumerState<AddFriendSheet> createState() => _AddFriendSheetState();
}

class _AddFriendSheetState extends ConsumerState<AddFriendSheet> {
  final _query = TextEditingController();
  final _code = TextEditingController();
  List<UserMatch>? _results;
  String? _codeError;
  String? _codeSuccess;
  bool _sending = false;

  @override
  void dispose() {
    _query.dispose();
    _code.dispose();
    super.dispose();
  }

  String? get _me => ref.read(currentUserProvider)?.id;

  Future<void> _search(String text) async {
    final me = _me;
    if (me == null) return;
    if (text.trim().runes.length < userSearchMinLength) {
      setState(() => _results = null);
      return;
    }
    final found = await ref
        .read(friendRepositoryProvider)
        .searchUsers(text, userId: me);
    if (mounted && _query.text == text) setState(() => _results = found);
  }

  Future<void> _sendByCode() async {
    final me = _me;
    if (me == null || _sending) return;
    setState(() {
      _sending = true;
      _codeError = null;
      _codeSuccess = null;
    });
    try {
      final profile = await ref
          .read(friendRepositoryProvider)
          .sendRequestByCode(_code.text, userId: me);
      _code.clear();
      _codeSuccess = FriendsStrings.requestSentTo(profile.fullName);
    } catch (error) {
      _codeError = friendFailureText(error);
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Future<void> _act(UserMatch m) async {
    final ok = await runFriendAction(
      context,
      ref,
      (repo, me) => switch (m.relation) {
        Relation.none => repo.sendRequest(m.profile.id, userId: me),
        Relation.outgoing => repo.cancelRequest(m.profile.id, userId: me),
        Relation.incoming => repo.acceptRequest(m.profile.id, userId: me),
        Relation.friend => Future<void>.value(),
      },
    );
    if (ok) await _search(_query.text);
  }

  @override
  Widget build(BuildContext context) {
    final code = ref.watch(myFriendCodeProvider).value;
    final share = ref.read(textSharerProvider);
    return friendSheetBody([
      const SheetTitle(FriendsStrings.addFriend),
      const FriendSheetLabel(FriendsStrings.byName),
      TextField(
        key: const ValueKey('add-friend-search'),
        controller: _query,
        textInputAction: TextInputAction.search,
        decoration: const InputDecoration(
          hintText: FriendsStrings.byNameHint,
          prefixIcon: Icon(Icons.search_rounded),
        ),
        onChanged: _search,
      ),
      if (_query.text.trim().isNotEmpty && _results == null)
        const Padding(
          padding: EdgeInsets.only(top: AppSpacing.sm),
          child: Text(
            FriendsStrings.searchTooShort,
            style: AppTextStyles.bodySecondary,
          ),
        ),
      if (_results case final results?) ...[
        const SizedBox(height: AppSpacing.sm),
        if (results.isEmpty)
          const Text(
            FriendsStrings.noUsers,
            style: AppTextStyles.bodySecondary,
          ),
        for (final m in results)
          Padding(
            padding: const EdgeInsets.only(top: AppSpacing.sm),
            child: UserMatchRow(
              key: ValueKey('add-user-${m.profile.id}'),
              match: m,
              onAction: () => _act(m),
            ),
          ),
      ],
      const FriendSheetLabel(FriendsStrings.myCode),
      Container(
        key: const ValueKey('my-friend-code'),
        padding: AppSpacing.cardPadding,
        decoration: BoxDecoration(
          color: AppColors.accentSoft,
          borderRadius: AppRadii.tileRadius,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: code == null
                      ? const SkeletonBox(height: 28)
                      : FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerLeft,
                          child: SelectableText(
                            FriendCode.display(code),
                            style: AppTextStyles.headline.copyWith(
                              color: AppColors.primaryBlue,
                              letterSpacing: 2,
                            ),
                          ),
                        ),
                ),
                IconButton(
                  tooltip: FriendsStrings.copyCode,
                  icon: const Icon(Icons.copy_rounded),
                  onPressed: code == null
                      ? null
                      : () async {
                          await Clipboard.setData(ClipboardData(text: code));
                          if (context.mounted) {
                            showMessage(context, FriendsStrings.codeCopied);
                          }
                        },
                ),
                IconButton(
                  tooltip: FriendsStrings.shareCode,
                  icon: const Icon(Icons.share_rounded),
                  onPressed: code == null
                      ? null
                      : () => share(FriendsStrings.shareCodeText(code)),
                ),
              ],
            ),
            const Text(
              FriendsStrings.myCodeBody,
              style: AppTextStyles.bodySecondary,
            ),
          ],
        ),
      ),
      const FriendSheetLabel(FriendsStrings.enterCode),
      TextField(
        key: const ValueKey('friend-code-input'),
        controller: _code,
        textCapitalization: TextCapitalization.characters,
        decoration: InputDecoration(
          hintText: FriendsStrings.enterCodeHint,
          prefixIcon: const Icon(Icons.qr_code_2_rounded),
          errorText: _codeError,
          errorMaxLines: 3,
        ),
        onSubmitted: (_) => _sendByCode(),
      ),
      if (_codeSuccess case final text?)
        Padding(
          padding: const EdgeInsets.only(top: AppSpacing.sm),
          child: Text(
            text,
            key: const ValueKey('friend-code-success'),
            style: AppTextStyles.bodySecondary.copyWith(
              color: AppColors.tileGreen,
            ),
          ),
        ),
      const SizedBox(height: AppSpacing.md),
      GradientButton(
        key: const ValueKey('friend-code-send'),
        label: FriendsStrings.sendByCode,
        showArrow: false,
        isLoading: _sending,
        onPressed: _sendByCode,
      ),
      const FriendSheetLabel(FriendsStrings.inviteToApp),
      const Text(
        FriendsStrings.inviteToAppBody,
        style: AppTextStyles.bodySecondary,
      ),
      const SizedBox(height: AppSpacing.sm),
      OutlinedButton.icon(
        key: const ValueKey('invite-to-app'),
        onPressed: () => share(FriendsStrings.appInviteText(code ?? '')),
        icon: const Icon(Icons.send_rounded),
        label: const Text(FriendsStrings.inviteToApp),
      ),
    ]);
  }
}

/// A "Kullanıcı ara" result: name, avatar, mutual friends, one action.
class UserMatchRow extends StatelessWidget {
  const UserMatchRow({super.key, required this.match, required this.onAction});

  final UserMatch match;
  final VoidCallback onAction;

  @override
  Widget build(BuildContext context) {
    return PersonRow(
      profile: match.profile,
      subtitle: FriendsStrings.mutualCount(match.mutualFriends),
      trailing: [
        switch (match.relation) {
          Relation.none => FilledButton.icon(
            onPressed: onAction,
            icon: const Icon(Icons.person_add_alt_1_rounded, size: 18),
            label: const Text(FriendsStrings.add),
          ),
          Relation.outgoing => OutlinedButton(
            onPressed: onAction,
            child: const Text(FriendsStrings.requested),
          ),
          Relation.incoming => FilledButton(
            onPressed: onAction,
            child: const Text(FriendsStrings.accept),
          ),
          Relation.friend => const Padding(
            padding: EdgeInsets.symmetric(horizontal: AppSpacing.sm),
            child: Text(
              FriendsStrings.friendLabel,
              style: AppTextStyles.bodySecondary,
            ),
          ),
        },
      ],
    );
  }
}
