import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/core.dart';
import '../../data/data.dart';

/// Where a child is right now, in words for their family.
@immutable
class ChildStatus {
  const ChildStatus(
    this.title,
    this.detail, {
    required this.icon,
    this.tone = Tone.plain,
    this.where,
  });

  final String title;
  final String detail;
  final IconData icon;
  final Tone tone;

  /// Null on a day without school.
  final Whereabouts? where;

  /// Off when they are elsewhere, so that the page does not say they are in a
  /// lesson.
  bool get inClass => where is InSchool;

  /// Whether lunch and the way home are still theirs to have.
  bool get dayGoesOn => switch (where) {
    InSchool() || InSickBay() || MissedBus() || OnBus() || OffBus() => true,
    Collected() || SentHome() || Away() || null => false,
  };

  /// Whether they had a school day worth drawing.
  bool get hasDay => dayGoesOn || where is Collected;

  static ChildStatus of(BuildContext context, Student child) {
    final fmt = context.fmt;
    final today = context.watch<SchoolClock>().today;
    final transport = context.watch<TransportStore>();
    final timetable = context.watch<TimetableStore>();

    if (timetable.classDay(child.classId, today).isEmpty) {
      final next = nextSchoolDay(today);
      return ChildStatus(
        'No school today',
        'Back on ${fmt.weekday(next)}, first bell at '
            '${fmt.minute(TimetableStore.dayStart)}.',
        icon: Symbols.weekend_rounded,
      );
    }

    String when(DateTime? at) => at == null ? '' : ' at ${fmt.time(at)}';
    final where = transport.whereabouts(child.id);
    return switch (where) {
      Collected(:final pass, :final at) => ChildStatus(
        'Left at ${fmt.time(at)}',
        'Collected by ${pass.pickupBy}.',
        icon: Symbols.door_open_rounded,
        where: where,
      ),
      SentHome(:final visit, :final at) => ChildStatus(
        'Sent home at ${fmt.time(at)}',
        '${visit.complaint}, seen in the sick bay at ${fmt.time(visit.at)}. '
            '${visit.care}',
        icon: Symbols.medical_services_rounded,
        tone: Tone.warn,
        where: where,
      ),
      // Nobody closed the visit, but nobody is still lying there either.
      InSickBay(:final visit) when _over(context) => ChildStatus(
        'School is over',
        'Was in the sick bay from ${fmt.time(visit.at)}. ${visit.complaint}.',
        icon: Symbols.done_all_rounded,
        where: where,
      ),
      InSickBay(:final visit) => ChildStatus(
        'In the sick bay',
        '${visit.complaint}, at ${fmt.time(visit.at)}. ${visit.care}',
        icon: Symbols.medical_services_rounded,
        tone: Tone.warn,
        where: where,
      ),
      OnBus(:final trip) => ChildStatus(
        trip.run == TripRun.morning ? 'On the bus' : 'On the bus home',
        _ride(transport, trip, child),
        icon: Symbols.directions_bus_rounded,
        tone: Tone.good,
        where: where,
      ),
      OffBus(:final stop, :final at) => ChildStatus(
        'Off the bus',
        'Got off${stop == null ? '' : ' at ${stop.name}'}${when(at)}.',
        icon: Symbols.home_rounded,
        tone: Tone.good,
        where: where,
      ),
      MissedBus(:final place, :final at) => ChildStatus(
        'The bus left without ${child.firstName}',
        '${child.firstName} was not at $place${when(at)}.',
        icon: Symbols.priority_high_rounded,
        tone: Tone.warn,
        where: where,
      ),
      Away(mark: AttendanceMark.absent, :final at) => ChildStatus(
        'Not in school',
        'Marked absent${when(at)}.',
        icon: Symbols.cancel_rounded,
        tone: Tone.bad,
        where: where,
      ),
      Away() => ChildStatus(
        'Away today',
        'The school knows and has excused it.',
        icon: Symbols.event_busy_rounded,
        where: where,
      ),
      InSchool() => _inSchool(context, child, where),
    };
  }

  static bool _over(BuildContext context) =>
      context.read<SchoolClock>().minuteOfDay >= TimetableStore.dayEnd;

  /// Where the bus is that they are on.
  static String _ride(TransportStore transport, Trip trip, Student child) {
    final route = transport.route(trip.routeId);
    if (trip.run == TripRun.morning) {
      return '${route.name} is on its way to school.';
    }
    final stop = route.stop(child.stopId);
    if (stop == null) return '${route.name}.';
    final minutes = transport.minutesTo(trip, stop.id);
    return minutes == null
        ? 'Past ${stop.name}.'
        : minutes == 0
        ? 'At ${stop.name} now.'
        : 'About ${Fmt.minutes(minutes)} to ${stop.name}.';
  }

  /// In school as far as anyone knows, or still to come.
  static ChildStatus _inSchool(
    BuildContext context,
    Student child,
    InSchool where,
  ) {
    final fmt = context.fmt;
    final attendance = context.read<AttendanceStore>();
    final minute = context.read<SchoolClock>().minuteOfDay;
    ChildStatus here(
      String title,
      String detail, {
      IconData icon = Symbols.check_circle_rounded,
      Tone tone = Tone.good,
    }) => ChildStatus(title, detail, icon: icon, tone: tone, where: where);

    if (_over(context)) {
      return here(
        'School is over',
        'The last bell went at ${fmt.minute(TimetableStore.dayEnd)}.',
        icon: Symbols.done_all_rounded,
        tone: Tone.plain,
      );
    }
    switch (where) {
      case InSchool(from: Collected() || SentHome(), :final at?):
        return here('Back in school', 'Came in at ${fmt.time(at)}.');
      case InSchool(from: InSickBay(), :final at?):
        return here('Back in class', 'Left the sick bay at ${fmt.time(at)}.');
      case _:
    }
    final mark = attendance.standing(child.id, fmt.now);
    final cameIn = attendance.arrivalOf(child.id, fmt.now)?.at;
    if (mark == AttendanceMark.late ||
        mark == AttendanceMark.present ||
        cameIn != null) {
      final marked = attendance.standingSince(child.id, fmt.now);
      return mark == AttendanceMark.present
          ? here('In school', 'Marked present at ${fmt.time(marked!)}.')
          : here(
              'In school, came late',
              cameIn == null
                  ? 'Marked late at ${fmt.time(marked!)}.'
                  : 'Came in at ${fmt.time(cameIn)}.',
              icon: Symbols.schedule_rounded,
              tone: Tone.warn,
            );
    }
    final register = attendance.register(child.classId, fmt.now);
    if (where case InSchool(from: OnBus(), :final at?)) {
      final why = register == null
          ? 'The register for ${child.classId} is not in yet.'
          : mark == null
          ? _joinedAfter(child)
          : 'The register was taken before that.';
      return here(
        'Arrived by bus',
        'Here since ${fmt.time(at)}. $why',
        icon: Symbols.directions_bus_rounded,
      );
    }
    if (minute < TimetableStore.dayStart) {
      return here(
        'Not started yet',
        'First bell at ${fmt.minute(TimetableStore.dayStart)}.',
        icon: Symbols.wb_twilight_rounded,
        tone: Tone.plain,
      );
    }
    return here(
      register == null ? 'No register yet' : 'Not marked today',
      register == null
          ? '${child.classId} has not been marked today.'
          : _joinedAfter(child),
      icon: Symbols.pending_rounded,
      tone: Tone.plain,
    );
  }

  /// Someone new to a class is not on a register taken before that.
  static String _joinedAfter(Student child) =>
      'The register for ${child.classId} was taken before ${child.firstName} '
      'joined the class.';
}
