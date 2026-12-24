import 'package:material_ui/material_ui.dart';

import '../../data/data.dart';

/// A place on the wall chart: which day, counted from 0, and which lesson,
/// counted from 1.
typedef Spot = ({int column, int slot});

/// `Monday` for 1, up to `Friday` for 5.
String weekdayName(int weekday) =>
    const ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday'][weekday - 1];

/// A lesson and where it hangs on the wall chart.
@immutable
class ChartLesson {
  const ChartLesson(this.day, {required this.column});

  final DayLesson day;
  final int column;

  Lesson get lesson => day.lesson;
  Spot get spot => (column: column, slot: lesson.slot);

  /// Whether two tiles say the same thing, wherever they hang.
  bool looksLike(ChartLesson? other) =>
      other != null &&
      other.lesson.classId == lesson.classId &&
      other.lesson.subjectId == lesson.subjectId &&
      other.lesson.teacherId == lesson.teacherId &&
      other.lesson.room == lesson.room &&
      other.day.teacherId == day.teacherId &&
      other.day.needsCover == day.needsCover;
}

/// Where everything sits on the wall chart: a column of times, then five days
/// of seven lessons, with thin rows where the breaks are.
@immutable
class ChartPlan {
  const ChartPlan({
    required this.width,
    required this.rowHeight,
    required this.gutter,
  });

  final double width;
  final double rowHeight;

  /// The column of times on the left.
  final double gutter;

  static const columns = 5;
  static const gap = 5.0;

  /// The thin row a break takes.
  static const rest = 22.0;

  double get columnWidth => (width - gutter) / columns;

  static double _tall(Period p, double row) => switch (p.kind) {
    PeriodKind.assembly => 0,
    PeriodKind.lesson => row,
    PeriodKind.recess || PeriodKind.lunch => rest,
  };

  /// The top edge of a stretch of the bell schedule.
  double topOf(Period period) => TimetableStore.bells
      .takeWhile((b) => b != period)
      .fold(0, (y, b) => y + _tall(b, rowHeight));

  double get height =>
      TimetableStore.bells.fold(0, (y, b) => y + _tall(b, rowHeight));

  Rect cell(Spot spot) => Rect.fromLTWH(
    gutter + spot.column * columnWidth + gap / 2,
    topOf(TimetableStore.periodForSlot(spot.slot)) + gap / 2,
    columnWidth - gap,
    rowHeight - gap,
  );

  /// A whole day, for the band behind today.
  Rect column(int column) => Rect.fromLTWH(
    gutter + column * columnWidth,
    -gap / 2,
    columnWidth,
    height + gap,
  );

  /// The day under a horizontal position, or null over the times.
  int? columnAt(double x) {
    final column = ((x - gutter) / columnWidth).floor();
    return column >= 0 && column < columns ? column : null;
  }

  /// The place under a point. A break counts as the lesson nearest to it.
  Spot? spotAt(Offset at) {
    final column = columnAt(at.dx);
    if (column == null || at.dy < -rowHeight / 2) return null;
    if (at.dy > height + rowHeight / 2) return null;
    var best = 1;
    var least = double.infinity;
    for (var slot = 1; slot <= TimetableStore.slots; slot++) {
      final away = (cell((column: column, slot: slot)).center.dy - at.dy).abs();
      if (away < least) {
        least = away;
        best = slot;
      }
    }
    return (column: column, slot: best);
  }

  static final spots = <Spot>[
    for (var column = 0; column < columns; column++)
      for (var slot = 1; slot <= TimetableStore.slots; slot++)
        (column: column, slot: slot),
  ];

  @override
  bool operator ==(Object other) =>
      other is ChartPlan &&
      other.width == width &&
      other.rowHeight == rowHeight &&
      other.gutter == gutter;

  @override
  int get hashCode => Object.hash(width, rowHeight, gutter);
}
