import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../app/nav.dart';
import '../../core/core.dart';
import '../../data/data.dart';
import 'week_owner.dart';

/// How full someone's week is: the number of lessons, and a small map of when
/// they are. Opens their timetable.
class WeekMap extends StatelessWidget {
  const WeekMap(this.teacher, {super.key});

  final Staff teacher;

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    final type = context.type;
    final timetable = context.watch<TimetableStore>();
    final lessons = lessonsAWeek(timetable, teacher.id);
    final large = MediaQuery.textScalerOf(context).scale(10) > 13;
    final words = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('$lessons', style: type.figure),
        Text(
          lessons == 1 ? 'lesson a week' : 'lessons a week',
          style: type.row,
        ),
        const SizedBox(height: 3),
        Text(
          'See their timetable',
          style: type.label.copyWith(color: p.accent, fontSize: 15),
        ),
      ],
    );
    final map = ExcludeSemantics(
      child: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: 5,
        children: [
          for (var day = 1; day <= 5; day++)
            Column(
              spacing: 4,
              children: [
                for (var slot = 1; slot <= TimetableStore.slots; slot++)
                  _Cell(
                    filled: timetable
                        .weekly(teacherId: teacher.id, weekday: day)
                        .any((l) => l.slot == slot),
                    order: day + slot,
                  ),
                Text(
                  const ['M', 'T', 'W', 'T', 'F'][day - 1],
                  textScaler: TextScaler.noScaling,
                  style: type.caption.copyWith(fontSize: 12, height: 1.3),
                ),
              ],
            ),
        ],
      ),
    );
    return Panel(
      onTap: () => context.open(Feature.timetable, arg: teacher.id),
      child: large
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 16,
              children: [words, map],
            )
          : Row(
              children: [
                Expanded(child: words),
                map,
              ],
            ),
    );
  }
}

/// One slot of the week. Taught ones fill in, in a wave across the map.
class _Cell extends StatelessWidget {
  const _Cell({required this.filled, required this.order});

  final bool filled;
  final int order;

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    return SizedBox(
      width: 25,
      height: 11,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: p.line,
          borderRadius: BorderRadius.circular(4),
        ),
        child: !filled
            ? null
            : Reveal(
                order: order ~/ 2,
                from: Offset.zero,
                scale: .3,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: p.accent,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              ),
      ),
    );
  }
}
