import 'academics.dart';
import 'campus.dart';
import 'operations.dart';

/// Where a student is on a school day, as far as the school knows.
sealed class Whereabouts {
  const Whereabouts();

  /// Since when. Null when nobody noted it.
  DateTime? get at;
}

/// Gone, with whoever showed a gate pass.
final class Collected extends Whereabouts {
  const Collected(this.pass);

  final GatePass pass;

  @override
  DateTime get at => pass.usedAt!;
}

/// Gone home ill.
final class SentHome extends Whereabouts {
  const SentHome(this.visit);

  final HealthVisit visit;

  @override
  DateTime get at => visit.outcomeAt;
}

/// Resting in the sick bay.
final class InSickBay extends Whereabouts {
  const InSickBay(this.visit);

  final HealthVisit visit;

  @override
  DateTime get at => visit.outcomeAt;
}

/// On a bus, to school or home.
final class OnBus extends Whereabouts {
  const OnBus(this.trip, this.at);

  final Trip trip;

  @override
  final DateTime? at;
}

/// Off the bus home.
final class OffBus extends Whereabouts {
  const OffBus(this.trip, this.at, this.stop);

  final Trip trip;

  /// Null for someone whose stop is on another route by now.
  final BusStop? stop;

  @override
  final DateTime? at;
}

/// Not there when the bus left, and not seen since.
final class MissedBus extends Whereabouts {
  const MissedBus(this.trip, this.at, this.stop);

  final Trip trip;
  final BusStop? stop;

  @override
  final DateTime? at;

  /// Where they were not: "Lakeside" in the morning, "the bus" on the way home.
  String get place => switch ((trip.run, stop)) {
    (TripRun.morning, final stop?) => stop.name,
    (TripRun.morning, null) => 'the stop',
    (TripRun.afternoon, _) => 'the bus',
  };
}

/// Marked absent, or away with permission.
final class Away extends Whereabouts {
  const Away(this.mark, this.at);

  /// Absent or excused.
  final AttendanceMark mark;

  @override
  final DateTime? at;
}

/// In school, or nothing says otherwise.
final class InSchool extends Whereabouts {
  const InSchool([this.at, this.from]);

  /// When somebody last saw them come in, or go back to class.
  @override
  final DateTime? at;

  /// Where they came from: a bus, the sick bay, or having left already. Null
  /// when nobody noted it.
  final Whereabouts? from;
}
