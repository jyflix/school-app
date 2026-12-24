import 'package:material_ui/material_ui.dart';

import '../core/core.dart';
import '../data/data.dart';

/// When something is due, coloured by how close it is.
class DueTag extends StatelessWidget implements Roomy {
  const DueTag(this.due, {super.key});

  final DateTime due;

  @override
  Widget build(BuildContext context) {
    final fmt = context.fmt;
    final late = due.isBefore(fmt.now);
    final close = due.difference(fmt.now).inHours < 24;
    return Tag(
      late
          ? 'Overdue'
          : sameDay(due, fmt.now)
          ? fmt.time(due)
          : fmt.day(due),
      icon: late ? Symbols.error_rounded : Symbols.schedule_rounded,
      tone: late
          ? Tone.bad
          : close
          ? Tone.warn
          : Tone.plain,
    );
  }
}
