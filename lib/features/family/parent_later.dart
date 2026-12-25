import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../app/nav.dart';
import '../../core/core.dart';
import '../../data/data.dart';
import 'family_bits.dart';

/// Lunch, clubs and the way home.
class LaterToday extends StatelessWidget {
  const LaterToday(this.child, {super.key});

  final Student child;

  @override
  Widget build(BuildContext context) {
    final fmt = context.fmt;
    final today = context.select((SchoolClock c) => c.today);
    final minute = context.select((SchoolClock c) => c.minuteOfDay);
    if (!isSchoolDay(today)) return const SizedBox.shrink();
    final canteen = context.watch<CanteenStore>();
    final order = canteen.orderFor(child.id, today);
    final lunch = TimetableStore.bells.firstWhere(
      (b) => b.kind == PeriodKind.lunch,
    );
    // Whether someone is collecting them.
    context.watch<FrontDeskStore>();
    final transport = context.watch<TransportStore>();
    bool stays(int minute) => transport.staysUntil(child.id, today, minute);
    final clubs = context
        .watch<CommunityStore>()
        .clubsOf(child.id)
        .where((c) => c.weekday == today.weekday && stays(c.time));
    void openLunch() => context.open(Feature.canteen, arg: child.id);
    return Section(
      title: 'Later today',
      child: SlideOnChange(
        value: child.id,
        child: Rows(
          indent: 58,
          children: [
            if (order != null)
              RowTile(
                leading: IconMark(Feature.canteen.icon, quiet: true),
                title: Fmt.list([
                  for (final id in order.dishIds) canteen.dish(id).name,
                ]),
                subtitle: 'Lunch at ${fmt.minute(lunch.start)}',
                trailing: canteen.clashes(order).isNotEmpty
                    ? const Tag(
                        'Allergy',
                        icon: Symbols.warning_rounded,
                        tone: Tone.bad,
                      )
                    : null,
                onTap: openLunch,
              )
            else if (minute < lunch.end && stays(lunch.start))
              ActionRow(
                leading: IconMark(Feature.canteen.icon, quiet: true),
                title: 'No lunch ordered',
                detail: 'Lunch is at ${fmt.minute(lunch.start)}',
                action: 'Order',
                onAction: openLunch,
              ),
            for (final c in clubs)
              RowTile(
                leading: IconMark(Feature.clubs.icon, quiet: true),
                title: c.name,
                subtitle: '${fmt.minute(c.time)}, ${c.place}',
                onTap: () => context.open(Feature.clubs, arg: c.id),
              ),
            _GoingHome(child),
          ],
        ),
      ),
    );
  }
}

/// The bus and its stop, unless they are not taking it.
class _GoingHome extends StatelessWidget {
  const _GoingHome(this.child);

  final Student child;

  @override
  Widget build(BuildContext context) {
    final fmt = context.fmt;
    final today = context.select((SchoolClock c) => c.today);
    context
      ..watch<FrontDeskStore>()
      ..watch<AttendanceStore>();
    final transport = context.watch<TransportStore>();
    final pass = transport.collection(child.id, today);
    if (pass != null) {
      return RowTile(
        leading: IconMark(Feature.gatePass.icon, quiet: true),
        title: pass.usedAt == null
            ? '${pass.pickupBy} is collecting'
            : 'Collected by ${pass.pickupBy}',
        subtitle: pass.usedAt == null
            ? 'At ${fmt.time(pass.pickupAt)}, code ${pass.code}'
            : 'At ${fmt.time(pass.usedAt!)}',
        onTap: () => context.open(Feature.gatePass, arg: pass.id),
      );
    }

    final route = transport.routeOfStudent(child.id);
    final stop = route?.stop(child.stopId);
    final trip = route == null
        ? null
        : transport.trip(route.id, TripRun.afternoon);
    final away = trip == null ? null : transport.whyAway(trip, child);
    if (trip == null || stop == null || away != null) {
      final over =
          context.select((SchoolClock c) => c.minuteOfDay) >=
          TimetableStore.dayEnd;
      final ends =
          'School ${over ? 'ended' : 'ends'} at '
          '${fmt.minute(TimetableStore.dayEnd)}';
      return RowTile(
        leading: const IconMark(Symbols.home_rounded, quiet: true),
        title: away == null ? ends : 'Not taking the bus',
        subtitle: away == null ? 'No bus pass this term' : ends,
        onTap: () => context.open(Feature.bus),
      );
    }
    final off = transport.gotOffStop(trip, child.id);
    final at = fmt.minute(transport.timeAt(trip, stop));
    final due =
        trip.state != TripState.waiting ||
        transport.minutesTo(trip, stop.id) != null;
    // A club after school and the bus cannot both be right. The parent knows
    // which it is.
    final club = context
        .watch<CommunityStore>()
        .clubsOf(child.id)
        .where(
          (c) => c.weekday == today.weekday && c.time >= TimetableStore.dayEnd,
        )
        .firstOrNull;
    return RowTile(
      leading: IconMark(Feature.bus.icon, quiet: true),
      title: '${route!.name} bus',
      subtitle: off != null
          ? 'Got off at ${off.name}'
          : trip.state == TripState.finished
          ? 'The run home has finished'
          : [
              due ? 'At ${stop.name} by $at' : 'Was due at ${stop.name} at $at',
              if (trip.delayMinutes > 0)
                'running ${trip.delayMinutes} min late',
              if (club != null)
                'unless ${child.firstName} stays for ${club.name}',
            ].join(', '),
      trailing: trip.state == TripState.running && off == null
          ? const Tag('On the way', tone: Tone.live)
          : null,
      onTap: () => context.open(Feature.bus),
    );
  }
}

/// The newest notice for everyone or for a child's class, pinned and swinging
/// slightly.
class LatestNotice extends StatelessWidget {
  const LatestNotice(this.child, {super.key});

  final Student child;

  @override
  Widget build(BuildContext context) {
    final me = context.watch<SessionStore>().me;
    // One for the class of another of their children would only mislead here.
    final notices = [
      for (final n in context.watch<CommunityStore>().noticesFor(me.id))
        if (n.audience.classIds.isEmpty ||
            n.audience.classIds.contains(child.classId))
          n,
    ];
    if (notices.isEmpty) return const SizedBox.shrink();
    // Pinned ones come first in the list, but this is about what is new.
    final top = notices.reduce(
      (a, b) => b.postedAt.isAfter(a.postedAt) ? b : a,
    );
    final p = context.colors;
    final type = context.type;
    return Section(
      title: 'From the school',
      action: 'All notices',
      onAction: () => context.open(Feature.notices),
      child: Padding(
        padding: const EdgeInsets.only(top: 8),
        child: Swing(
          angle: .02,
          child: Stack(
            clipBehavior: Clip.none,
            alignment: Alignment.topCenter,
            children: [
              Panel(
                onTap: () => context.open(Feature.notices, arg: top.id),
                padding: const EdgeInsets.fromLTRB(18, 24, 18, 18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(top.title, style: type.heading),
                    const SizedBox(height: 4),
                    Text(
                      top.body,
                      style: type.small,
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      '${context.read<DirectoryStore>().nameOf(top.authorId)}, '
                      '${context.fmt.dayInline(top.postedAt)}',
                      style: type.caption,
                    ),
                  ],
                ),
              ),
              Positioned(
                top: -7,
                child: Container(
                  width: 18,
                  height: 18,
                  decoration: BoxDecoration(
                    color: p.accent,
                    shape: BoxShape.circle,
                    border: Border.all(color: p.canvas, width: 2.5),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
