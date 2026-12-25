import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/core.dart';

/// Opens the phone's dialler, or says so when there is none.
Future<void> callNumber(BuildContext context, String phone) => _launch(
  context,
  Uri(scheme: 'tel', path: phone.replaceAll(RegExp(r'[^0-9+]'), '')),
  'This device cannot make calls. The number is $phone.',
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
  // A long address may go on in the next line, after the @.
  'No mail app is set up. The address is '
  '${address.replaceAll('@', '@\u200b')}.',
);

Future<void> _launch(BuildContext context, Uri uri, String sorry) async {
  var opened = false;
  try {
    opened = await launchUrl(uri);
  } on Exception {
    opened = false;
  }
  if (!opened && context.mounted) Toast.problem(context, sorry);
}
