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
    final clubs = context
        .watch<CommunityStore>()
        .clubsOf(child.id)
        .where((c) => c.weekday == today.weekday);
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
            else if (minute < lunch.end)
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

/// The bus and its stop, unless someone is collecting them early.
class _GoingHome extends StatelessWidget {
  const _GoingHome(this.child);

  final Student child;

  @override
  Widget build(BuildContext context) {
    final fmt = context.fmt;
    final today = context.select((SchoolClock c) => c.today);
    final pass = context
        .watch<FrontDeskStore>()
        .passes(studentId: child.id)
        .where(
          (p) => p.state != PassState.cancelled && sameDay(p.pickupAt, today),
        )
        .firstOrNull;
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

    final transport = context.watch<TransportStore>();
    final route = transport.routeOfStudent(child.id);
    final stop = route?.stop(child.stopId);
    if (route == null || stop == null) {
      return RowTile(
        leading: const IconMark(Symbols.home_rounded, quiet: true),
        title: 'School ends at ${fmt.minute(TimetableStore.dayEnd)}',
        subtitle: 'No bus pass this term',
        onTap: () => context.open(Feature.bus),
      );
    }
    final trip = transport.trip(route.id, TripRun.afternoon);
    final off = trip.dropped.contains(child.id);
    return RowTile(
      leading: IconMark(Feature.bus.icon, quiet: true),
      title: '${route.name} bus',
      subtitle: off
          ? 'Got off at ${stop.name}'
          : trip.delayMinutes > 0
          ? 'At ${stop.name} by '
                '${fmt.minute(stop.afternoon + trip.delayMinutes)}, '
                'running ${trip.delayMinutes} min late'
          : 'At ${stop.name} by ${fmt.minute(stop.afternoon)}',
      trailing: trip.state == TripState.running && !off
          ? const Tag('On the way', tone: Tone.live)
          : null,
      onTap: () => context.open(Feature.bus),
    );
  }
}

/// The newest notice from the school, pinned and swinging slightly.
class LatestNotice extends StatelessWidget {
  const LatestNotice({super.key});

  @override
  Widget build(BuildContext context) {
    final me = context.watch<SessionStore>().me;
    final notices = context.watch<CommunityStore>().noticesFor(me.id);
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
