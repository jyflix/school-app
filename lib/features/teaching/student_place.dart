import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../app/lessons.dart';
import '../../app/today_frame.dart';
import '../../core/core.dart';
import '../../data/data.dart';
import 'student_flags.dart';

/// Where a student is at this moment, as far as the school knows.
DayMoment whereabouts(
  BuildContext context,
  Student student,
  List<StudentFlag> flags,
) {
  final fmt = context.fmt;
  final directory = context.watch<DirectoryStore>();
  final timetable = context.watch<TimetableStore>();
  final transport = context.watch<TransportStore>();
  final clock = context.watch<SchoolClock>();
  final attendance = context.watch<AttendanceStore>();
  String when(DateTime? at) => at == null ? '' : ' at ${fmt.time(at)}';

  switch (transport.whereabouts(student.id)) {
    case Collected() || SentHome() || InSickBay():
      // Said in the first of the flags as well, with as much of the reason as
      // this member of staff may see.
      final flag = flags.firstWhere((f) => f.away);
      return DayMoment(
        eyebrow: 'Now',
        title: flag.text,
        detail: flag.detail ?? '',
        live: false,
      );
    case Away(:final mark):
      final register = attendance.registerWith(student.id, clock.today);
      return DayMoment(
        eyebrow: 'Today',
        title: mark == AttendanceMark.absent
            ? 'Absent'
            : 'Away with permission',
        detail: register == null
            ? 'The register is not in yet'
            : 'Register taken by ${directory.nameOf(register.takenBy)} '
                  'at ${fmt.time(register.takenAt)}',
        live: false,
      );
    case OnBus(:final trip):
      return DayMoment(title: 'On the bus', detail: transport.position(trip));
    case OffBus(:final stop, :final at):
      return DayMoment(
        eyebrow: 'Today',
        title: 'Off the bus',
        detail: 'Got off${stop == null ? '' : ' at ${stop.name}'}${when(at)}',
        live: false,
      );
    case MissedBus(:final place, :final at):
      return DayMoment(
        eyebrow: 'Now',
        title: 'The bus left without ${student.firstName}',
        detail: 'Not at $place${when(at)}',
        live: false,
      );
    case InSchool():
      final next = nextSchoolDay(clock.today);
      return lessonMoment(
        context,
        timetable.classDay(student.classId, clock.today),
        clock.minuteOfDay,
        after:
            'Back ${fmt.dayInline(next)} at '
            '${fmt.minute(TimetableStore.dayStart)}',
      );
  }
}

/// A student against the sky as it is now, with where they are written on the
/// hill below.
class StudentBanner extends StatelessWidget {
  const StudentBanner(this.student, {super.key, required this.place});

  final Student student;
  final DayMoment place;

  static const _horizon = 104.0;

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    final type = context.type;
    final minute = context.select((SchoolClock c) => c.minuteOfDay);
    return ClipRRect(
      borderRadius: BorderRadius.circular(Corners.panel),
      child: LayoutBuilder(
        builder: (context, box) => TweenAnimationBuilder<double>(
          tween: Tween(begin: -.05, end: TodayFrame.dial.positionOf(minute)),
          duration: context.motion(const Duration(milliseconds: 1500)),
          curve: Motion.enter,
          builder: (context, t, child) => CustomPaint(
            painter: SkyPainter(
              t: t,
              arc: SunArc(width: box.maxWidth, top: 30, horizon: _horizon),
              hill: p.hill,
              hillShade: p.hillShade,
              dark: p.isDark,
              sunRadius: 15,
              hillTop: _horizon + 6,
              showSundial: false,
            ),
            child: child,
          ),
          child: Column(
            children: [
              const SizedBox(height: 56),
              Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: p.hill,
                  shape: BoxShape.circle,
                ),
                child: Avatar(student, size: 84),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 8, 18, 18),
                child: MergeSemantics(
                  child: Column(
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          if (place.live) ...[
                            const LiveDot(size: 10),
                            const SizedBox(width: 8),
                          ],
                          Flexible(
                            child: Text(
                              [place.eyebrow, ?place.badge].join(', '),
                              style: type.caption.copyWith(color: Colors.white),
                            ),
                          ),
                        ],
                      ),
                      Text(
                        place.title,
                        textAlign: TextAlign.center,
                        style: type.title.copyWith(color: Colors.white),
                      ),
                      if (place.detail.isNotEmpty)
                        Text(
                          place.detail,
                          textAlign: TextAlign.center,
                          style: type.small.copyWith(color: Colors.white),
                        ),
                    ],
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
