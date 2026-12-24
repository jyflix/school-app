import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../app/nav.dart';
import '../../core/core.dart';
import '../../data/data.dart';

/// Tells a student on their Today page that someone is collecting them early
/// today. Takes no room on any other day.
class LeavingEarly extends StatelessWidget {
  const LeavingEarly(this.studentId, {super.key});

  final String studentId;

  @override
  Widget build(BuildContext context) {
    context.select((SchoolClock c) => c.minuteOfDay);
    final now = context.fmt.now;
    final passes = [
      for (final p in context.watch<FrontDeskStore>().passes(
        studentId: studentId,
      ))
        if (p.state == PassState.active && sameDay(p.pickupAt, now)) p,
    ]..sort((a, b) => a.pickupAt.compareTo(b.pickupAt));
    if (passes.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 18),
      child: Column(
        spacing: 10,
        children: [for (final p in passes) _Pickup(p, now: now)],
      ),
    );
  }
}

class _Pickup extends StatelessWidget {
  const _Pickup(this.pass, {required this.now});

  final GatePass pass;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final time = context.fmt.time(pass.pickupAt);
    final missed = pass.pickupAt.isBefore(now);
    return Panel(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      child: RowTile(
        leading: IconMark(Feature.gatePass.icon),
        title: missed ? 'You were due at $time' : 'Leaving at $time',
        subtitle: missed
            ? 'Ask at the front desk if nobody has come for you.'
            : 'Meet ${pass.pickupBy} at the front desk.',
        maxSubtitleLines: 3,
        onTap: () => context.open(Feature.gatePass, arg: pass.id),
      ),
    );
  }
}
