import 'package:material_ui/material_ui.dart';

import '../../app/theme/app_text_styles.dart';

/// The small label above a form field (event and expense forms).
class FormLabel extends StatelessWidget {
  const FormLabel(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(left: 8, top: 18, bottom: 8),
    child: Text(text, style: AppTextStyles.label.copyWith(fontSize: 14)),
  );
}
