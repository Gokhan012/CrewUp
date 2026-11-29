import 'package:material_ui/material_ui.dart';

import 'failure_text.dart';

/// Shows [message] as a snack bar, replacing the current one.
void showMessage(BuildContext context, String message) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message)));
}

/// Shows a failure's Turkish [message] as a snack bar; for an [unknown]
/// failure debug builds add the last logged error (see [FailureText]).
/// Never shows raw exception text.
void showFailureMessage(
  BuildContext context,
  String message, {
  required bool unknown,
}) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: FailureText(message, unknown: unknown)));
}
