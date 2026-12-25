import '../models/models.dart';
import 'bus_riders.dart';
import 'transport_store.dart';

/// The one answer to where a student is.
extension StudentWhereabouts on TransportStore {
  /// Where a student is now, or was last seen [on] another day. The most recent
  /// thing that happened wins, whether the bus, the register, the front desk or
  /// the sick bay knows of it. Every page that says where a child is asks this.
  Whereabouts whereabouts(String studentId, {DateTime? on}) {
    final date = on ?? now;
    final home = _ride(studentId, date, TripRun.afternoon);
    // Whatever is put right at school while they are on the bus is about before.
    if (home is OnBus || home is OffBus) return home!;

    final mark = attendance.standing(studentId, date);
    final away =
        mark == AttendanceMark.absent || mark == AttendanceMark.excused;
    final came = switch (_ride(studentId, date, TripRun.morning)) {
      // The register knows who got to class, and the bus may not have finished.
      OnBus() when mark != null && !away => null,
      MissedBus() when mark != null => null,
      final ride => ride,
    };
    final seen = frontDesk.lastSeen(studentId, date) ?? came;
    final last = home == null || (seen?.at?.isAfter(home.at ?? now) ?? false)
        ? seen
        : home;

    // A mark says that they are not in class. It does not say where else.
    final since = attendance.standingSince(studentId, date);
    final markedAfter =
        last?.at == null || (since?.isAfter(last!.at!) ?? false);
    return switch (last) {
      null ||
      InSchool() ||
      MissedBus() when away && markedAfter => Away(mark!, since),
      _ => last ?? const InSchool(),
    };
  }

  /// Whether someone is in the sick bay with this visit. Not once they have
  /// left, whatever became of the visit.
  bool restsNow(HealthVisit visit) => switch (whereabouts(visit.studentId)) {
    InSickBay(visit: final last) => last.id == visit.id,
    _ => false,
  };

  /// What a day's buses of one run know about a student.
  Whereabouts? _ride(String studentId, DateTime date, TripRun run) {
    Whereabouts? missed;
    for (final r in routes) {
      final t = trip(r.id, run, date: date);
      if (t.boarded.contains(studentId)) {
        final on = OnBus(t, gotOnAt(t, studentId));
        if (run == TripRun.morning) {
          return t.finishedAt == null ? on : InSchool(t.finishedAt, on);
        }
        return t.dropped.contains(studentId)
            ? OffBus(t, gotOffAt(t, studentId), gotOffStop(t, studentId))
            : on;
      }
      if (t.left.contains(studentId)) {
        final stop = boardingStop(t, directory.student(studentId));
        missed = MissedBus(t, stop == null ? null : leftAt(t, stop), stop);
      }
    }
    return missed;
  }
}
