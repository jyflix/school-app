import 'package:material_ui/material_ui.dart';

import '../../app/nav.dart';
import '../../app/today_frame.dart';
import '../../core/core.dart';

class DriverToday extends StatelessWidget {
  const DriverToday({super.key});

  @override
  Widget build(BuildContext context) => TodayFrame(
    momentAt: (minute) => bellMoment(context, minute),
    children: const [],
  );
}

/// Pages for this part of the app.
final transportPages = <Feature, PageBuilder>{
  Feature.trip: (arg) => PageFrame(title: Feature.trip.title),
  Feature.riders: (arg) => PageFrame(title: Feature.riders.title),
  Feature.vehicleCheck: (arg) => PageFrame(title: Feature.vehicleCheck.title),
  Feature.bus: (arg) => PageFrame(title: Feature.bus.title),
  Feature.transport: (arg) => PageFrame(title: Feature.transport.title),
};
