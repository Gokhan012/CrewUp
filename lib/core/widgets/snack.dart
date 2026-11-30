import 'package:material_ui/material_ui.dart';

import 'failure_text.dart';

void showMessage(BuildContext context, String message) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message)));
}

void showFailureMessage(
  BuildContext context,
  String message, {
  required bool unknown,
}) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: FailureText(message, unknown: unknown)));
}
