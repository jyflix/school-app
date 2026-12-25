import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../app/nav.dart';
import '../../app/today_frame.dart';
import '../../core/core.dart';
import '../../data/data.dart';
import '../transport/transport.dart' show BusAlarms;
import 'badge_rail.dart';
import 'desk_rows.dart';
import 'passes.dart';
import 'sign_in.dart';

/// The front desk's day: who is inside, who is leaving early, and what else has
/// come in this morning.
class FrontDeskToday extends StatelessWidget {
  const FrontDeskToday({super.key});

  static const _place = 'today';

  @override
  Widget build(BuildContext context) => TodayFrame(
    momentAt: (minute) => bellMoment(context, minute),
    children: const [
      BusAlarms(),
      _InsideNow(),
      _Actions(),
      _PickUps(),
      _SoFar(),
    ],
  );
}

/// How many visitors are in the building, with their badges on a rail that runs
/// off the edge of the screen.
class _InsideNow extends StatelessWidget {
  const _InsideNow();

  @override
  Widget build(BuildContext context) {
    final inside = context.watch<FrontDeskStore>().inside;
    final type = context.type;
    final side = PageFrame.margin(context);
    final large = hasLargeText(context);
    void open([Object? _]) => context.open(Feature.visitors);
    final count = Pressable(
      onTap: open,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          CountUp(inside.length, style: type.figure),
          Text(
            inside.length == 1 ? 'visitor inside' : 'visitors inside',
            style: type.body,
          ),
        ],
      ),
    );
    final rail = BadgeRail(
      inside,
      place: FrontDeskToday._place,
      badge: 104,
      margin: large ? side : 14,
      onTap: open,
    );
    return Padding(
      padding: const EdgeInsets.only(top: 22),
      child: EdgeToEdge(
        child: large
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Padding(
                    padding: EdgeInsets.symmetric(horizontal: side),
                    child: count,
                  ),
                  const SizedBox(height: 12),
                  rail,
                ],
              )
            : Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(width: side),
                  SizedBox(width: 112, child: count),
                  Expanded(child: rail),
                ],
              ),
      ),
    );
  }
}

/// The two things the desk does all day.
class _Actions extends StatelessWidget {
  const _Actions();

  @override
  Widget build(BuildContext context) {
    final buttons = [
      AppButton(
        'Sign in a visitor',
        onPressed: () => signInVisitor(context, place: FrontDeskToday._place),
      ),
      AppButton(
        'Check a pass',
        kind: ButtonKind.soft,
        // A page of its own, since the tab may have been left on the list.
        onPressed: () =>
            context.push(const PassesPage(), name: Feature.passes.name),
      ),
    ];
    return Padding(
      padding: const EdgeInsets.only(top: 18),
      child: LayoutBuilder(
        builder: (context, box) {
          final needs = MediaQuery.textScalerOf(context).scale(124) + 46;
          return box.maxWidth < needs * 2 + 10
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: 10,
                  children: buttons,
                )
              : Row(
                  spacing: 10,
                  children: [for (final b in buttons) Expanded(child: b)],
                );
        },
      ),
    );
  }
}

class _PickUps extends StatelessWidget {
  const _PickUps();

  @override
  Widget build(BuildContext context) {
    final today = context.select((SchoolClock c) => c.today);
    final passes = context.watch<FrontDeskStore>().passes().where(
      (p) => p.state != PassState.cancelled && sameDay(p.pickupAt, today),
    );
    return Section(
      title: 'Leaving early today',
      action: 'All passes',
      onAction: () =>
          context.push(const PassesPage(list: true), name: Feature.passes.name),
      child: passes.isEmpty
          ? Text(
              'Nobody so far. Gate passes for today show here.',
              style: context.type.body,
            )
          : Rows(indent: 58, children: [for (final p in passes) PassRow(p)]),
    );
  }
}

/// Late arrivals, the sick bay and requests, each a tap away.
class _SoFar extends StatelessWidget {
  const _SoFar();

  @override
  Widget build(BuildContext context) {
    final desk = context.watch<FrontDeskStore>();
    final transport = context.watch<TransportStore>();
    final today = context.select((SchoolClock c) => c.today);
    final lates = desk.latesOn(today);
    final resting = desk
        .healthVisits()
        .where((v) => sameDay(v.at, today) && transport.restsNow(v))
        .length;
    final items = [
      (
        'Late arrivals',
        lates.length,
        lates.isEmpty ? 'none yet' : 'last ${context.fmt.time(lates.first.at)}',
        Feature.lateLog,
      ),
      ('Sick bay', resting, 'resting now', Feature.health),
      ('Requests', desk.openTickets, 'to answer', Feature.helpdesk),
    ];
    return Section(
      title: 'So far today',
      child: hasLargeText(context)
          ? Rows(
              children: [
                for (final (label, n, detail, feature) in items)
                  RowTile(
                    title: '$n $detail',
                    subtitle: label,
                    onTap: () => context.open(feature),
                  ),
              ],
            )
          : StatRow(
              children: [
                for (final (label, n, detail, feature) in items)
                  Stat(
                    label: label,
                    value: '$n',
                    detail: detail,
                    onTap: () => context.open(feature),
                  ),
              ],
            ),
    );
  }
}
