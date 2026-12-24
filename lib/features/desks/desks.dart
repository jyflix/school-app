import 'package:material_ui/material_ui.dart';

import '../../app/nav.dart';
import '../../app/today_frame.dart';
import '../../core/core.dart';

class LibrarianToday extends StatelessWidget {
  const LibrarianToday({super.key});

  @override
  Widget build(BuildContext context) => TodayFrame(
    momentAt: (minute) => bellMoment(context, minute),
    children: const [],
  );
}

class FrontDeskToday extends StatelessWidget {
  const FrontDeskToday({super.key});

  @override
  Widget build(BuildContext context) => TodayFrame(
    momentAt: (minute) => bellMoment(context, minute),
    children: const [],
  );
}

/// Pages for this part of the app.
final desksPages = <Feature, PageBuilder>{
  Feature.books: (arg) => PageFrame(title: Feature.books.title),
  Feature.desk: (arg) => PageFrame(title: Feature.desk.title),
  Feature.library: (arg) => PageFrame(title: Feature.library.title),
  Feature.reservations: (arg) => PageFrame(title: Feature.reservations.title),
  Feature.overdue: (arg) => PageFrame(title: Feature.overdue.title),
  Feature.visitors: (arg) => PageFrame(title: Feature.visitors.title),
  Feature.passes: (arg) => PageFrame(title: Feature.passes.title),
  Feature.lateLog: (arg) => PageFrame(title: Feature.lateLog.title),
};
