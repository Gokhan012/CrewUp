import 'package:material_ui/material_ui.dart';

import '../../../app/theme/app_spacing.dart';
import '../../../app/theme/app_text_styles.dart';
import '../domain/friendship.dart';
import 'friends_strings.dart';

/// The pieces every friends sheet shares: the Turkish failure text,
/// the scrolling sheet body and the section label.

String friendFailureText(Object error) => FriendsStrings.failure(
  error is FriendFailure ? error : UnknownFriendFailure(error),
);

Widget friendSheetBody(List<Widget> children) => SingleChildScrollView(
  padding: const EdgeInsets.fromLTRB(
    AppSpacing.screen,
    0,
    AppSpacing.screen,
    AppSpacing.xxl,
  ),
  child: Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: children,
  ),
);

class FriendSheetLabel extends StatelessWidget {
  const FriendSheetLabel(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: AppSpacing.xl, bottom: AppSpacing.sm),
    child: Text(text, style: AppTextStyles.title.copyWith(fontSize: 16)),
  );
}
