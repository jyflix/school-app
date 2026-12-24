import 'package:material_ui/material_ui.dart';

import '../../core/core.dart';
import '../../data/data.dart';

/// Below this share of days in school, a student needs a closer look.
const lowAttendance = .9;

/// School days in a row with the same mark. Someone ill for a week is one
/// spell, not five separate absences.
typedef Spell = ({AttendanceMark mark, DateTime from, DateTime to, int days});

/// Every spell of being late or away, newest first.
List<Spell> spellsOf(AttendanceStore attendance, String studentId) {
  final out = <Spell>[];
  var joined = false;
  for (final day in attendance.schoolDays().reversed) {
    final mark = attendance.markFor(studentId, day);
    if (mark == null || mark == AttendanceMark.present) {
      joined = false;
      continue;
    }
    final last = out.lastOrNull;
    // Each late morning is its own event, so those are never joined up.
    if (joined && last!.mark == mark && mark != AttendanceMark.late) {
      out.last = (mark: mark, from: day, to: last.to, days: last.days + 1);
    } else {
      out.add((mark: mark, from: day, to: day, days: 1));
    }
    joined = true;
  }
  return out;
}

extension MarkInk on AttendanceMark {
  /// This mark's colour, strong enough to draw a small icon in.
  Color inkIn(Palette p) => switch (this) {
    AttendanceMark.present => p.goodText,
    AttendanceMark.late => p.warnText,
    AttendanceMark.absent => p.badText,
    AttendanceMark.excused => p.inkSoft,
  };

  Tone get tone => switch (this) {
    AttendanceMark.present => Tone.good,
    AttendanceMark.late => Tone.warn,
    AttendanceMark.absent => Tone.bad,
    AttendanceMark.excused => Tone.plain,
  };
}

/// Counts of each mark as one divided bar, with its key. [unknown] is how many
/// students have no mark yet.
class MarkShare extends StatelessWidget {
  const MarkShare(this.sum, {super.key, this.unknown = 0});

  final AttendanceSummary sum;
  final int unknown;

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    return ShareBar(
      format: (v) => '${v.round()}',
      parts: [
        for (final (mark, n) in [
          (AttendanceMark.present, sum.present),
          (AttendanceMark.late, sum.late),
          (AttendanceMark.absent, sum.absent),
          (AttendanceMark.excused, sum.excused),
        ])
          (
            name: mark.label,
            value: n.toDouble(),
            color: mark.colorIn(p),
            icon: mark.icon,
          ),
        if (unknown > 0)
          (
            name: 'Not known yet',
            value: unknown.toDouble(),
            color: p.ink.withValues(alpha: .16),
            icon: Symbols.pending_rounded,
          ),
      ],
    );
  }
}
