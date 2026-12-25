import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../data/data.dart';

/// For anything that says what is on now, or how long ago something was. Builds
/// it again every minute, so that it does not go on saying what no longer holds.
SchoolClock watchMinute(BuildContext context) {
  context.select((SchoolClock c) => (c.today, c.minuteOfDay));
  return context.read<SchoolClock>();
}

/// Builds everything below it again when the day changes.
///
/// Phones keep an app open for days, and almost every page says "today" or
/// "tomorrow" somewhere. One that was left open overnight would go on meaning
/// the day before.
class NewDay extends StatefulWidget {
  const NewDay({super.key, required this.child});

  final Widget child;

  @override
  State<NewDay> createState() => _NewDayState();
}

class _NewDayState extends State<NewDay> {
  late final _clock = context.read<SchoolClock>();
  late DateTime _day;

  @override
  void initState() {
    super.initState();
    _day = _clock.today;
    _clock.addListener(_look);
  }

  @override
  void dispose() {
    _clock.removeListener(_look);
    super.dispose();
  }

  void _look() {
    if (_clock.today == _day) return;
    _day = _clock.today;
    context.visitChildElements(_again);
  }

  static void _again(Element element) => element
    ..markNeedsBuild()
    ..visitChildElements(_again);

  @override
  Widget build(BuildContext context) => widget.child;
}
