import 'package:material_ui/material_ui.dart';

import '../../app/theme/app_spacing.dart';
import '../../app/theme/app_text_styles.dart';
import '../motion.dart';

/// Opens a bottom sheet the same way everywhere: over the whole app (root
/// navigator, so the bottom navigation is dimmed too), drag handle and
/// rounded top from the theme, slide-up entrance with the app's curves,
/// and padding for the keyboard.
Future<T?> showAppSheet<T>({
  required BuildContext context,
  required WidgetBuilder builder,
}) {
  return showModalBottomSheet<T>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    sheetAnimationStyle: AnimationStyle(
      duration: Motion.duration(context, Motion.long),
      reverseDuration: Motion.duration(context, Motion.medium),
      curve: Motion.enter,
      reverseCurve: Motion.exit,
    ),
    builder: (sheetContext) => Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.viewInsetsOf(sheetContext).bottom,
      ),
      // The keyboard is handled here: sheets below see no inset, so a
      // sheet's own keyboard padding can't double it.
      child: MediaQuery.removeViewInsets(
        context: sheetContext,
        removeBottom: true,
        child: Builder(builder: builder),
      ),
    ),
  );
}

/// The title row of a sheet, in one size for every sheet.
class SheetTitle extends StatelessWidget {
  const SheetTitle(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: AppSpacing.md),
    child: Text(text, style: AppTextStyles.headline),
  );
}
