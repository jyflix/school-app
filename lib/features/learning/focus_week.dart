import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/core.dart';
import '../../data/data.dart';

/// Minutes of focus on each of the last seven days, today last.
class FocusWeek extends StatelessWidget {
  const FocusWeek(this.studentId, {super.key, this.height = 150});

  final String studentId;
  final double height;

  @override
  Widget build(BuildContext context) {
    final today = context.select((SchoolClock c) => c.today);
    final sessions = context.watch<LearningStore>().focusFor(studentId);
    final days = [for (var i = 6; i >= 0; i--) addDays(today, -i)];
    final minutes = [
      for (final d in days)
        sessions
            .where((s) => sameDay(s.finishedAt, d))
            .fold(0, (sum, s) => sum + s.minutes),
    ];
    final total = minutes.fold(0, (a, b) => a + b);
    if (total == 0) {
      return const EmptyState(
        title: 'No focus time yet',
        message: 'Finish a session and its minutes show up here.',
        compact: true,
        moment: .5,
      );
    }
    final labels = [for (final d in days) context.fmt.dayName(d)];
    final series = [
      ChartSeries('Minutes', [
        for (final m in minutes) m.toDouble(),
      ], color: context.colors.accent),
    ];
    String format(double v) => Fmt.minutes(v.round());
    return ChartFrame(
      title: '${Fmt.minutes(total)} of focus',
      subtitle: 'In the last seven days',
      labels: labels,
      series: series,
      format: format,
      child: BarChart(
        labels: labels,
        series: series,
        format: format,
        axisFormat: (v) => '${v.round()}',
        height: height,
        low: 0,
      ),
    );
  }
}

/// The chart of the week, then the sessions behind it.
void showFocusHistory(BuildContext context, String studentId) =>
    showSheet<void>(
      context,
      title: 'Your focus time',
      builder: (context) {
        final sessions = context.watch<LearningStore>().focusFor(studentId);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            FocusWeek(studentId),
            if (sessions.isNotEmpty) ...[
              const SizedBox(height: 18),
              Rows(
                children: [
                  for (final s in sessions.take(6))
                    RowTile(
                      title: s.subjectId == null
                          ? 'Focus'
                          : DirectoryStore.subject(s.subjectId!).name,
                      subtitle: context.fmt.dayTime(s.finishedAt),
                      trailing: Text(
                        Fmt.minutes(s.minutes),
                        style: context.type.number.copyWith(fontSize: 17),
                      ),
                    ),
                ],
              ),
            ],
          ],
        );
      },
    );
