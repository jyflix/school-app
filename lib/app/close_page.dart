import 'package:material_ui/material_ui.dart';

/// Closes the page of something that is about to be removed, and removes it
/// once the page is out of sight, so that it never shows as missing.
Future<void> closeThen(BuildContext context, VoidCallback remove) async {
  final route = ModalRoute.of(context);
  if (Navigator.of(context).canPop()) {
    Navigator.of(context).pop();
    await route?.completed;
  }
  remove();
}
