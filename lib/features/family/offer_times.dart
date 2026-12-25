import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/core.dart';
import '../../data/data.dart';
import 'family_bits.dart';
import 'letter_paper.dart';

/// Puts new meeting times on a teacher's sheet: a day, from when to when, and
/// how long each family gets.
class OfferTimes extends StatefulWidget {
  const OfferTimes({super.key});

  @override
  State<OfferTimes> createState() => _OfferTimesState();
}

class _OfferTimesState extends State<OfferTimes> {
  late DateTime _day = nextSchoolDay(context.read<SchoolClock>().today);
  int _from = 15 * 60;
  int _to = 16 * 60;
  int _minutes = 10;
  int _refused = 0;

  /// Every start that fits, and why some of them cannot be offered.
  List<({DateTime at, String? not})> _times(BuildContext context) {
    final me = context.watch<SessionStore>().me.id;
    final clock = context.watch<SchoolClock>();
    final taken = context.watch<FamilyStore>().slots(teacherId: me);
    final timetable = context.watch<TimetableStore>();
    final lessons = timetable.teacherDay(me, _day);
    final away = timetable.isAway(me, _day);
    final out = <({DateTime at, String? not})>[];
    for (var m = _from; m + _minutes <= _to; m += _minutes) {
      final at = atMinute(_day, m);
      final end = atMinute(_day, m + _minutes);
      final lesson = lessons
          .where((l) => l.period.start < m + _minutes && m < l.period.end)
          .firstOrNull;
      final already = taken.any(
        (s) => s.startsAt.isBefore(end) && at.isBefore(s.endsAt),
      );
      out.add((
        at: at,
        not: away
            ? 'on a day you have off'
            : !at.isAfter(clock.now)
            ? 'already past'
            : already
            ? 'already on your sheet'
            : lesson != null
            ? 'during ${lesson.lesson.classId} '
                  '${DirectoryStore.subject(lesson.lesson.subjectId).name}'
            : null,
      ));
    }
    return out;
  }

  void _offer(List<DateTime> fresh) {
    if (fresh.isEmpty) {
      Haptic.warn(context);
      return setState(() => _refused++);
    }
    final store = context.read<FamilyStore>();
    final me = context.read<SessionStore>().me.id;
    // One at a time, so that anything in between that is left out stays out.
    for (final at in fresh) {
      store.openSlots(
        me,
        at,
        at.add(Duration(minutes: _minutes)),
        minutes: _minutes,
      );
    }
    Haptic.success(context);
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final type = context.type;
    final p = context.colors;
    final fmt = context.fmt;
    final today = context.select((SchoolClock c) => c.today);
    final times = _times(context);
    final fresh = [
      for (final t in times)
        if (t.not == null) t.at,
    ];
    final leftOut = <String, List<DateTime>>{};
    for (final t in times) {
      if (t.not case final why?) (leftOut[why] ??= []).add(t.at);
    }
    final problem = _to <= _from
        ? 'The end has to be later than the start.'
        : times.isEmpty
        ? 'There is no room for ${Fmt.minutes(_minutes)} between those times.'
        : fresh.isEmpty
        ? 'None of those times can be offered. Try another day or time.'
        : null;
    final fields = [
      TimeField(
        label: 'From',
        value: _from,
        onChanged: (v) => setState(() => _from = v),
      ),
      TimeField(
        label: 'To',
        value: _to,
        onChanged: (v) => setState(() => _to = v),
      ),
    ];
    return PageFrame(
      title: 'Offer times',
      bottom: AppButton(
        fresh.isEmpty
            ? 'Offer times'
            : 'Offer ${Fmt.count(fresh.length, 'time')}',
        wide: true,
        icon: Symbols.more_time_rounded,
        onPressed: () => _offer(fresh),
      ),
      children: [
        const SizedBox(height: 4),
        DateField(
          label: 'Day',
          value: _day,
          first: today,
          last: addDays(today, 180),
          schoolDaysOnly: true,
          onChanged: (d) => setState(() => _day = d),
        ),
        const SizedBox(height: 16),
        if (context.largeText)
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 16,
            children: fields,
          )
        else
          Row(
            spacing: 12,
            children: [for (final f in fields) Expanded(child: f)],
          ),
        const SizedBox(height: 16),
        Labelled(
          'Time for each family',
          child: Choices(
            wrap: true,
            options: const [
              (10, '10 min'),
              (15, '15 min'),
              (20, '20 min'),
              (30, '30 min'),
            ],
            value: _minutes,
            onChanged: (v) => setState(() => _minutes = v),
          ),
        ),
        const SizedBox(height: 26),
        Shake(
          trigger: _refused,
          child: Resize(
            child: LetterPaper(
              striped: false,
              padding: const EdgeInsets.fromLTRB(18, 18, 18, 18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      DateLeaf(_day),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              fresh.isEmpty
                                  ? 'Nothing to offer yet'
                                  : '${Fmt.count(fresh.length, 'new time')} '
                                        'on your sheet',
                              style: type.heading,
                            ),
                            Text(fmt.weekday(_day), style: type.small),
                          ],
                        ),
                      ),
                    ],
                  ),
                  if (problem != null)
                    ProblemLine(problem)
                  else ...[
                    const SizedBox(height: 14),
                    Wrap(
                      spacing: 14,
                      runSpacing: 7,
                      children: [
                        for (final at in fresh)
                          Text(
                            fmt.time(at),
                            style: type.number.copyWith(fontSize: 16),
                          ),
                      ],
                    ),
                  ],
                  for (final MapEntry(key: why, value: at) in leftOut.entries)
                    Padding(
                      padding: const EdgeInsets.only(top: 10),
                      child: Text(
                        'Left out: '
                        '${at.length == 1 ? fmt.time(at.single) : '${at.length} times'}, '
                        '$why.',
                        style: type.small.copyWith(color: p.inkSoft),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}
