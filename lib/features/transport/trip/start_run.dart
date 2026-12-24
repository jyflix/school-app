import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../core/core.dart';
import '../../../data/data.dart';
import '../shared/words.dart';

/// Starts a run, after asking about anything that looks wrong: a bus nobody has
/// checked today, or a start far too early. True when it has started.
///
/// [uncheckedIsFine] is for a button that already says there was no check.
Future<bool> startRun(
  BuildContext context,
  Trip trip, {
  bool uncheckedIsFine = false,
}) async {
  final transport = context.read<TransportStore>();
  final fmt = context.fmt;
  if (!uncheckedIsFine && transport.checkToday(trip.routeId) == null) {
    final sure = await confirm(
      context,
      title: 'The bus has not been checked today',
      message: 'Walk round it before you set off, to be sure it is safe.',
      action: 'Start without checking',
      cancel: 'Not yet',
      danger: true,
    );
    if (!sure || !context.mounted) return false;
  }
  final first = transport.stopsFor(trip).first;
  final wait = transport.minutesTo(trip, first.id) ?? 0;
  if (wait > TransportStore.boardingMinutes) {
    final sure = await confirm(
      context,
      title: 'Start the ${trip.run.inline} now?',
      message:
          'It leaves ${first.name} at ${fmt.minute(transport.timeAt(trip, first))}, in '
          '${Fmt.minutes(wait)}. Families are told as soon as you start.',
      action: 'Start now',
    );
    if (!sure || !context.mounted) return false;
  }
  transport.start(trip.routeId, trip.run);
  Haptic.success(context);
  return true;
}
