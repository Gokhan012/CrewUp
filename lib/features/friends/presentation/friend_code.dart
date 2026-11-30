import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_radii.dart';
import '../../../app/theme/app_spacing.dart';
import '../../../app/theme/app_text_styles.dart';
import '../../../core/core_strings.dart';
import '../../../core/share.dart';
import '../../../core/widgets/app_sheet.dart';
import '../../../core/widgets/skeleton.dart';
import '../../../core/widgets/snack.dart';
import '../domain/friend_groups.dart';
import 'friend_sheet_parts.dart';
import 'friends_providers.dart';
import 'friends_strings.dart';

/// My personal friend code with copy and share buttons, in [color]. A
/// failed load shows a retry button instead.
class FriendCodeRow extends ConsumerWidget {
  const FriendCodeRow({
    super.key,
    this.color = AppColors.primaryBlue,
    this.iconColor,
    this.fontSize = 24,
  });

  final Color color;

  /// Null: the theme's icon color.
  final Color? iconColor;
  final double fontSize;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final value = ref.watch(myFriendCodeProvider);
    final code = value.value;
    final share = ref.read(textSharerProvider);
    if (code == null && value.hasError) {
      return Row(
        children: [
          Expanded(
            child: Text(
              FriendsStrings.codeLoadError,
              style: AppTextStyles.body.copyWith(color: color),
            ),
          ),
          IconButton(
            tooltip: CoreStrings.retry,
            color: iconColor,
            icon: const Icon(Icons.refresh_rounded),
            onPressed: () => ref.invalidate(myFriendCodeProvider),
          ),
        ],
      );
    }
    return Row(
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
                      color: color,
                      fontSize: fontSize,
                      letterSpacing: 2,
                    ),
                  ),
                ),
        ),
        IconButton(
          tooltip: FriendsStrings.copyCode,
          color: iconColor,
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
          color: iconColor,
          icon: const Icon(Icons.share_rounded),
          onPressed: code == null
              ? null
              : () => share(FriendsStrings.shareCodeText(code)),
        ),
      ],
    );
  }
}

/// [FriendCodeRow] on a light blue card, with what the code is for.
class MyFriendCodeCard extends StatelessWidget {
  const MyFriendCodeCard({super.key});

  @override
  Widget build(BuildContext context) => Container(
    key: const ValueKey('my-friend-code'),
    padding: AppSpacing.cardPadding,
    decoration: BoxDecoration(
      color: AppColors.accentSoft,
      borderRadius: AppRadii.tileRadius,
    ),
    child: const Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        FriendCodeRow(),
        Text(FriendsStrings.myCodeBody, style: AppTextStyles.bodySecondary),
      ],
    ),
  );
}

/// "Arkadaş kodum" on the profile.
Future<void> showMyFriendCodeSheet(BuildContext context) => showAppSheet<void>(
  context: context,
  builder: (_) => friendSheetBody(const [
    SheetTitle(FriendsStrings.myCode),
    MyFriendCodeCard(),
  ]),
);
