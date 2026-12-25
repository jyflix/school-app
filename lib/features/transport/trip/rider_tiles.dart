import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../app/people.dart';
import '../../../core/core.dart';
import '../../../data/data.dart';
import '../shared/full_tag.dart';
import '../shared/words.dart';
import 'correction.dart';
import 'stop_work.dart';

/// Finds a rider's picture on the trip page, for [rectOf], so that it can be sent
/// hopping onto the bus.
final class PictureKey extends GlobalKey {
  const PictureKey(this.riderId) : super.constructor();

  final String riderId;

  @override
  bool operator ==(Object other) =>
      other is PictureKey && other.riderId == riderId;

  @override
  int get hashCode => Object.hash(PictureKey, riderId);
}

/// Everyone who gets on or off at this stop, each with a big target to tick.
///
/// A handful are rows. A whole busload, as when school is out, is a wall of
/// faces, so that nobody has to scroll to find a name.
class RidersHere extends StatelessWidget {
  const RidersHere({super.key, required this.work, required this.onTick});

  final StopWork work;
  final ValueChanged<Student> onTick;

  static const _tooManyForRows = 8;

  @override
  Widget build(BuildContext context) {
    watchBuses(context);
    final riders = work.riders;
    if (riders.length <= _tooManyForRows) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final (i, s) in riders.indexed) ...[
            if (i > 0)
              Divider(height: 1, indent: 72, color: context.colors.line),
            Reveal(
              key: ValueKey(s.id),
              order: i,
              child: _RiderRow(work, s, onTick),
            ),
          ],
        ],
      );
    }
    return LayoutBuilder(
      builder: (context, box) {
        final text = MediaQuery.textScalerOf(context).scale(1);
        final across = (box.maxWidth / (112 * text.clamp(1, 1.5)))
            .floor()
            .clamp(2, 6);
        const gap = 8.0;
        final width = (box.maxWidth - gap * (across - 1)) / across;
        return Wrap(
          spacing: gap,
          runSpacing: gap,
          children: [
            for (final (i, s) in riders.indexed)
              Reveal(
                key: ValueKey(s.id),
                order: i ~/ 2,
                scale: .9,
                child: SizedBox(
                  width: width,
                  child: _RiderBlock(work, s, onTick),
                ),
              ),
          ],
        );
      },
    );
  }
}

/// A rider's picture, which leaves its place empty once they are on the bus.
class _Seat extends StatelessWidget {
  const _Seat({
    required this.rider,
    required this.gone,
    required this.faded,
    required this.live,
    required this.size,
  });

  final Student rider;
  final bool gone;
  final bool faded;
  final bool live;
  final double size;

  @override
  Widget build(BuildContext context) => SizedBox.square(
    key: PictureKey(rider.id),
    dimension: size,
    child: Stack(
      alignment: Alignment.center,
      children: [
        DecoratedBox(
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(color: context.colors.line, width: 2),
          ),
          child: SizedBox.square(dimension: size - 6),
        ),
        AnimatedScale(
          duration: gone ? Duration.zero : context.motion(Motion.slow),
          curve: Motion.pop,
          scale: gone ? 0 : 1,
          child: AnimatedOpacity(
            duration: context.motion(Motion.base),
            opacity: faded ? .35 : 1,
            child: Avatar(rider, size: size, live: live && !faded),
          ),
        ),
      ],
    ),
  );
}

class _RiderRow extends StatelessWidget {
  const _RiderRow(this.work, this.rider, this.onTick);

  final StopWork work;
  final Student rider;
  final ValueChanged<Student> onTick;

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    final type = context.type;
    final done = work.done(rider);
    final away = work.whyAway(rider);
    final name = rider.firstName;
    // Nothing to say about a child the school already knows is elsewhere.
    final canStay =
        !done && (away == null || work.trip.skipped.contains(rider.id));
    final large = context.largeText;
    final on = context.read<TransportStore>().gotOnStop(work.trip, rider.id);
    final state =
        away ??
        (!done
            ? describe(context, rider)
            : !work.boarding
            ? 'Got off'
            : on == null || on.id == work.stop.id
            ? 'On the bus'
            : 'Got on at ${on.name}');
    return Row(
      children: [
        Expanded(
          child: Pressable(
            onTap: () => onTick(rider),
            selected: done,
            label:
                '${rider.name}, $state. '
                '${done
                    ? 'Undo'
                    : work.boarding
                    ? '$name is on the bus'
                    : '$name got off'}',
            excludeChildSemantics: true,
            dip: .98,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Row(
                children: [
                  _Seat(
                    rider: rider,
                    gone: done && work.boarding,
                    faded: away != null,
                    live: !work.boarding && !done,
                    size: 56,
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          rider.name,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: type.title.copyWith(
                            fontSize: 20,
                            color: away != null ? p.inkFaint : null,
                          ),
                        ),
                        Swap(
                          value: state,
                          child: Text(
                            state,
                            style: type.small.copyWith(
                              fontWeight: done ? FontWeight.w600 : null,
                            ),
                          ),
                        ),
                        if (rider.allergies.isNotEmpty && !done && away == null)
                          Padding(
                            padding: const EdgeInsets.only(top: 5),
                            child: AllergyTag(rider),
                          ),
                        if (canStay && large)
                          Padding(
                            padding: const EdgeInsets.only(top: 6),
                            child: _AwayButton(work: work, rider: rider),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  if (away == null) TickRing(done: done),
                ],
              ),
            ),
          ),
        ),
        if (canStay && !large) ...[
          const SizedBox(width: 6),
          _AwayButton(work: work, rider: rider),
        ],
      ],
    );
  }
}

/// Marks a rider as not travelling, or takes that back. On the way home, that
/// they never got on.
class _AwayButton extends StatelessWidget {
  const _AwayButton({required this.work, required this.rider});

  final StopWork work;
  final Student rider;

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    final trip = work.trip;
    final never = work.boarding ? null : Correction.never(rider);
    final skipped = trip.skipped.contains(rider.id) && work.boarding;
    return RoundButton(
      icon: skipped ? Symbols.undo_rounded : Symbols.person_off_rounded,
      label:
          never?.words ??
          '${rider.firstName} is '
              '${skipped ? 'travelling after all' : 'not travelling'}',
      size: 52,
      color: skipped ? p.ink : p.inkSoft,
      background: p.surface,
      onTap: () {
        if (never != null) return never.make(context, trip);
        final transport = context.read<TransportStore>();
        transport.setTravelling(
          transport.trip(trip.routeId, trip.run),
          rider.id,
          travelling: skipped,
          by: context.read<SessionStore>().me.id,
        );
      },
    );
  }
}

class _RiderBlock extends StatelessWidget {
  const _RiderBlock(this.work, this.rider, this.onTick);

  final StopWork work;
  final Student rider;
  final ValueChanged<Student> onTick;

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    final type = context.type;
    final done = work.done(rider);
    final away = work.whyAway(rider);
    return Pressable(
      onTap: () => onTick(rider),
      selected: done,
      label:
          '${rider.name}, ${away ?? (done ? 'on the bus' : 'not on the bus yet')}',
      excludeChildSemantics: true,
      child: AnimatedContainer(
        duration: context.motion(Motion.base),
        padding: const EdgeInsets.fromLTRB(6, 12, 6, 10),
        decoration: BoxDecoration(
          color: done ? p.wash : p.surface,
          borderRadius: BorderRadius.circular(Corners.tile),
        ),
        child: Column(
          children: [
            Stack(
              alignment: Alignment.center,
              children: [
                _Seat(
                  rider: rider,
                  gone: done,
                  faded: away != null,
                  live: false,
                  size: 54,
                ),
                if (done) const TickRing(done: true, size: 44),
              ],
            ),
            const SizedBox(height: 7),
            Text(
              rider.firstName,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: type.row.copyWith(
                fontWeight: FontWeight.w700,
                color: away != null ? p.inkFaint : null,
              ),
            ),
            Text(
              away ?? rider.lastName,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: type.caption.copyWith(color: p.inkSoft),
            ),
          ],
        ),
      ),
    );
  }
}

/// A ring to tick, which fills and draws its tick.
class TickRing extends StatelessWidget {
  const TickRing({super.key, required this.done, this.size = 48});

  final bool done;
  final double size;

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    return AnimatedContainer(
      duration: context.motion(Motion.base),
      curve: Motion.enter,
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: done ? p.accent : p.canvas,
        border: Border.all(color: done ? p.accent : p.inkFaint, width: 2.5),
      ),
      child: DrawnTick(
        done: done,
        size: size * .58,
        width: 4,
        color: p.onAccent,
      ),
    );
  }
}

/// Something the driver should know about a rider.
class AllergyTag extends StatelessWidget {
  const AllergyTag(this.rider, {super.key});

  final Student rider;

  @override
  Widget build(BuildContext context) => FullTag(
    'Allergy: ${Fmt.list([for (final a in rider.allergies) a.toLowerCase()])}',
    icon: Symbols.medical_information_rounded,
    tone: Tone.warn,
  );
}
