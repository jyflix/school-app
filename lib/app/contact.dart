import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/core.dart';

/// Opens the phone's dialler, or says so when there is none.
Future<void> callNumber(BuildContext context, String phone) => _launch(
  context,
  Uri(scheme: 'tel', path: phone.replaceAll(RegExp(r'[^0-9+]'), '')),
  'This device cannot make calls. The number is $phone.',
  copy: phone,
);

/// Starts an email in the phone's mail app.
Future<void> sendEmail(
  BuildContext context,
  String address, {
  String? subject,
}) => _launch(
  context,
  Uri(
    scheme: 'mailto',
    path: address,
    query: subject == null ? null : 'subject=${Uri.encodeComponent(subject)}',
  ),
  'No mail app is set up. The address is ${_folded(context, address)}.',
  copy: address,
);

/// [address] with places to go on in the next line: after the @, and at the
/// dots as well where large words leave little room.
String _folded(BuildContext context, String address) {
  final folded = address.replaceAll('@', '@\u200b');
  return context.cramped ? folded.replaceAll('.', '\u200b.') : folded;
}

Future<void> _launch(
  BuildContext context,
  Uri uri,
  String sorry, {
  required String copy,
}) async {
  var opened = false;
  try {
    opened = await launchUrl(uri);
  } on Exception {
    opened = false;
  }
  if (opened || !context.mounted) return;
  Toast.problem(
    context,
    sorry,
    action: 'Copy',
    onAction: () {
      Clipboard.setData(ClipboardData(text: copy));
      if (context.mounted) Toast.show(context, 'Copied');
    },
  );
}
