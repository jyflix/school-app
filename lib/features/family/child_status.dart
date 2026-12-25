import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/core.dart';
import '../../data/data.dart';

/// How much of the school day still applies to a child.
enum Whereabouts {
  /// At school, or about to be.
  school,

  /// On the bus home, or already off it.
  goingHome,

  /// Collected early by someone with a gate pass.
  collected,

  /// Never came, or was sent home, or there is no school.
  away,
}

/// Where a child is right now, as far as the school knows.
@immutable
class ChildStatus {
  const ChildStatus(
    this.title,
    this.detail, {
    required this.icon,
    this.tone = Tone.plain,
    this.where = Whereabouts.school,
  });

  final String title;
  final String detail;
  final IconData icon;
  final Tone tone;
  final Whereabouts where;

  /// Off when they are elsewhere, so that the page does not say they are in a
  /// lesson.
  bool get inSchool => where == Whereabouts.school;

  /// Whether lunch and the way home are still theirs to have.
  bool get dayGoesOn => inSchool || where == Whereabouts.goingHome;

  /// Reads the register, the bus, the sick bay and the gate. The most recent
  /// thing that happened wins.
  static ChildStatus of(BuildContext context, Student child) {
    final fmt = context.fmt;
    final clock = context.watch<SchoolClock>();
    final today = clock.today;
    final attendance = context.watch<AttendanceStore>();
    final desk = context.watch<FrontDeskStore>();
    final transport = context.watch<TransportStore>();
    final timetable = context.watch<TimetableStore>();

    if (timetable.classDay(child.classId, today).isEmpty) {
      final next = nextSchoolDay(today);
      return ChildStatus(
        'No school today',
        'Back on ${fmt.weekday(next)}, first bell at '
            '${fmt.minute(TimetableStore.dayStart)}.',
        icon: Symbols.weekend_rounded,
        where: Whereabouts.away,
      );
    }

    final left = desk
        .passes(studentId: child.id)
        .where((p) => p.usedAt != null && sameDay(p.usedAt!, today))
        .firstOrNull;
    if (left != null) {
      return ChildStatus(
        'Left at ${fmt.time(left.usedAt!)}',
        'Collected by ${left.pickupBy}.',
        icon: Symbols.door_open_rounded,
        where: Whereabouts.collected,
      );
    }

    final visit = desk
        .healthVisits(studentId: child.id)
        .where((v) => sameDay(v.at, today))
        .firstOrNull;
    if (visit != null && visit.outcome != CareOutcome.backToClass) {
      final home = visit.outcome == CareOutcome.sentHome;
      return ChildStatus(
        home ? 'Sent home' : 'In the sick bay',
        '${visit.complaint}, at ${fmt.time(visit.at)}. ${visit.care}',
        icon: Symbols.medical_services_rounded,
        tone: Tone.warn,
        where: home ? Whereabouts.away : Whereabouts.school,
      );
    }

    // Until the register is in, the front desk and approved leave count.
    final mark = attendance.standing(child.id, today);
    final taken = attendance.registerWith(child.id, today)?.takenAt;
    final at = taken == null ? '' : ' at ${fmt.time(taken)}';
    final cameIn = attendance.arrivalOf(child.id, today)?.at;
    if (mark == AttendanceMark.excused) {
      return const ChildStatus(
        'Away today',
        'The school knows and has excused it.',
        icon: Symbols.event_busy_rounded,
        where: Whereabouts.away,
      );
    }
    if (mark == AttendanceMark.absent) {
      return ChildStatus(
        'Not in school',
        'Marked absent$at.',
        icon: Symbols.cancel_rounded,
        tone: Tone.bad,
        where: Whereabouts.away,
      );
    }

    if (_onTheWayHome(context, child, transport) case final home?) return home;

    if (clock.minuteOfDay < TimetableStore.dayStart) {
      return _before(context, child, transport);
    }
    if (clock.minuteOfDay >= TimetableStore.dayEnd) {
      return ChildStatus(
        'School is over',
        'The last bell went at ${fmt.minute(TimetableStore.dayEnd)}.',
        icon: Symbols.done_all_rounded,
      );
    }
    return switch (mark) {
      AttendanceMark.late => ChildStatus(
        'In school, came late',
        cameIn == null ? 'Marked late$at.' : 'Came in at ${fmt.time(cameIn)}.',
        icon: Symbols.schedule_rounded,
        tone: Tone.warn,
      ),
      AttendanceMark.present => ChildStatus(
        'In school',
        'Marked present$at.',
        icon: Symbols.check_circle_rounded,
        tone: Tone.good,
      ),
      _ => _unmarked(
        context,
        child,
        transport,
        // Someone new to the class is not on a register taken before that.
        joinedAfter: attendance.register(child.classId, today) != null,
      ),
    };
  }

  /// No mark yet, so say what the bus knows.
  static ChildStatus _unmarked(
    BuildContext context,
    Student child,
    TransportStore transport, {
    required bool joinedAfter,
  }) {
    final why = joinedAfter
        ? 'The register for ${child.classId} was taken before '
              '${child.firstName} joined the class.'
        : null;
    final route = transport.routeOfStudent(child.id);
    final trip = route == null
        ? null
        : transport.trip(route.id, TripRun.morning);
    final arrived = trip?.finishedAt;
    if (arrived != null && trip!.boarded.contains(child.id)) {
      return ChildStatus(
        'Arrived by bus',
        'Here since ${context.fmt.time(arrived)}. '
            '${why ?? 'The register for ${child.classId} is not in yet.'}',
        icon: Symbols.directions_bus_rounded,
        tone: Tone.good,
      );
    }
    return ChildStatus(
      joinedAfter ? 'Not marked today' : 'No register yet',
      why ?? '${child.classId} has not been marked today.',
      icon: Symbols.pending_rounded,
    );
  }

  static ChildStatus _before(
    BuildContext context,
    Student child,
    TransportStore transport,
  ) {
    final route = transport.routeOfStudent(child.id);
    final trip = route == null
        ? null
        : transport.trip(route.id, TripRun.morning);
    if (trip != null &&
        trip.state == TripState.running &&
        trip.boarded.contains(child.id)) {
      return ChildStatus(
        'On the bus',
        '${route!.name} is on its way to school.',
        icon: Symbols.directions_bus_rounded,
        tone: Tone.good,
      );
    }
    return ChildStatus(
      'Not started yet',
      'First bell at ${context.fmt.minute(TimetableStore.dayStart)}.',
      icon: Symbols.wb_twilight_rounded,
    );
  }

  /// Null until the afternoon bus has them.
  static ChildStatus? _onTheWayHome(
    BuildContext context,
    Student child,
    TransportStore transport,
  ) {
    final route = transport.routeOfStudent(child.id);
    if (route == null) return null;
    final stop = route.stop(child.stopId);
    final trip = transport.trip(route.id, TripRun.afternoon);
    if (stop == null || trip.state == TripState.waiting) return null;
    if (trip.dropped.contains(child.id)) {
      return ChildStatus(
        'Off the bus',
        'Got off at ${transport.gotOffStop(trip, child.id)!.name}.',
        icon: Symbols.home_rounded,
        tone: Tone.good,
        where: Whereabouts.goingHome,
      );
    }
    if (trip.state != TripState.running || !trip.boarded.contains(child.id)) {
      return null;
    }
    final minutes = transport.minutesTo(trip, stop.id);
    return ChildStatus(
      'On the bus home',
      minutes == null
          ? 'Past ${stop.name}.'
          : minutes == 0
          ? 'At ${stop.name} now.'
          : 'About ${Fmt.minutes(minutes)} to ${stop.name}.',
      icon: Symbols.directions_bus_rounded,
      tone: Tone.good,
      where: Whereabouts.goingHome,
    );
  }
}
