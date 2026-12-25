import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../app/mood.dart';
import '../../app/nav.dart';
import '../../app/people.dart';
import '../../core/core.dart';
import '../../data/data.dart';
import 'steady.dart';
import 'weather.dart';

/// How a student feels, told as weather. Nobody else can see it.
class MoodPage extends StatelessWidget {
  const MoodPage({super.key});

  @override
  Widget build(BuildContext context) {
    final me = context.watch<SessionStore>().focusStudent;
    final today = context.select((SchoolClock c) => c.today);
    final moods = context.watch<LearningStore>().moodsFor(me.id);
    return PageFrame(
      title: Feature.mood.title,
      subtitle: 'Only you can see this',
      children: steady(context, [
        _Today(me: me, key: ValueKey(today)),
        if (stormyDays(moods, today) case final days when days >= 2)
          _Talk(me: me, days: days),
        _Month(moods: moods, today: today),
      ]),
    );
  }
}

/// How many stormy days in a row lead up to now, newest first. Weekends do not
/// break the run, and one from last week does not count.
int stormyDays(List<MoodEntry> newestFirst, DateTime today) {
  var run = 0;
  var from = today;
  for (final m in newestFirst) {
    // Three days covers a weekend.
    if (daysBetween(m.date, from) > 3 || m.level != 1) break;
    run++;
    from = m.date;
  }
  return run;
}

class _Today extends StatefulWidget {
  const _Today({super.key, required this.me});

  final Student me;

  @override
  State<_Today> createState() => _TodayState();
}

class _TodayState extends State<_Today> {
  late final _note = TextEditingController(
    text: _entry(context.read<LearningStore>())?.note,
  );

  MoodEntry? _entry(LearningStore learning) =>
      learning.moodOn(widget.me.id, learning.clock.today);

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  void _pick(int level) => context.read<LearningStore>().logMood(
    widget.me.id,
    level,
    // Changing the weather keeps what was written about the day.
    note: _note.text.trim(),
  );

  void _write(String text) {
    final learning = context.read<LearningStore>();
    final level = _entry(learning)?.level;
    if (level != null) {
      learning.logMood(widget.me.id, level, note: text.trim());
    }
  }

  @override
  Widget build(BuildContext context) {
    final type = context.type;
    final level = _entry(context.watch<LearningStore>())?.level;
    final today = context.select((SchoolClock c) => c.today);
    final weather = level == null ? null : moodWeather[level - 1];
    final scale = MediaQuery.textScalerOf(context).scale(16) / 16;
    final hill = 64 + 34 * scale;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        WeatherScene(
          level: level,
          height: 176 + hill,
          hillShare: hill / (176 + hill),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Swap(
                  value: level,
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      weather?.name ?? 'What is it like today?',
                      style: (level == null ? type.title : type.display)
                          .copyWith(color: Colors.white),
                    ),
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  context.fmt.weekday(today),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: type.small.copyWith(color: Colors.white),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 18),
        MoodPicker(level: level, onPick: _pick),
        Unfold(
          open: level != null,
          child: Padding(
            padding: const EdgeInsets.only(top: 18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Swap(
                  value: level,
                  child: Text(weather?.reply ?? '', style: type.body),
                ),
                const SizedBox(height: 14),
                AppField(
                  controller: _note,
                  lines: 2,
                  maxLength: 280,
                  hint: 'Write a note about today, if you like',
                  help: 'Saved as you type. Only you can see it.',
                  onChanged: _write,
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// A nudge towards a person, after more than one bad day.
class _Talk extends StatelessWidget {
  const _Talk({required this.me, required this.days});

  final Student me;
  final int days;

  @override
  Widget build(BuildContext context) {
    final directory = context.watch<DirectoryStore>();
    final teacher = directory.homeroomTeacherOf(me.id);
    final role =
        classTeacher(directory, directory.classById(me.classId)) == null
        ? 'looks after your class for now'
        : 'is your class teacher';
    return Padding(
      padding: const EdgeInsets.only(top: 22),
      child: Panel(
        color: context.colors.wash,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Avatar(teacher),
                const SizedBox(width: 14),
                Expanded(
                  child: Text(
                    '$days stormy days in a row',
                    style: context.type.heading,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              'It can help to tell someone. ${teacher.displayName} $role and '
              'will only know what you choose to write.',
              style: context.type.body.copyWith(color: context.colors.inkSoft),
            ),
            const SizedBox(height: 14),
            AppButton(
              'Write to ${teacher.displayName}',
              icon: Symbols.chat_bubble_rounded,
              onPressed: () {
                final chat = context.read<ChatStore>();
                final thread = chat.openWith(me.id, teacher.id);
                context.open(Feature.chat, arg: thread.id);
              },
            ),
          ],
        ),
      ),
    );
  }
}

/// A month of small skies, and what they add up to.
class _Month extends StatefulWidget {
  const _Month({required this.moods, required this.today});

  final List<MoodEntry> moods;
  final DateTime today;

  @override
  State<_Month> createState() => _MonthState();
}

class _MonthState extends State<_Month> {
  /// Null follows today.
  DateTime? _month;
  DateTime? _day;

  @override
  Widget build(BuildContext context) {
    final type = context.type;
    final month = _month ?? DateTime(widget.today.year, widget.today.month);
    final entries = [
      for (final m in widget.moods)
        if (m.date.year == month.year && m.date.month == month.month) m,
    ];
    final picked = _day == null
        ? null
        : entries.where((m) => sameDay(m.date, _day!)).firstOrNull;
    return Section(
      title: _observation(entries),
      top: 34,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (entries.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(bottom: 14),
              child: _Counts(entries),
            ),
          MonthGrid(
            month: month,
            first: widget.moods.isEmpty ? widget.today : widget.moods.last.date,
            last: widget.today,
            onMonth: (m) => setState(() {
              _month = m;
              _day = null;
            }),
            day: (context, date) {
              final entry = entries
                  .where((m) => sameDay(m.date, date))
                  .firstOrNull;
              final monday = addDays(date, 1 - date.weekday);
              bool thisWeek(DateTime d) {
                final days = daysBetween(monday, d);
                return days >= 0 && days < 7;
              }

              return _DayCell(
                date: date,
                entry: entry,
                // Weeks with nothing to show fold down to their numbers.
                roomy:
                    thisWeek(widget.today) ||
                    entries.any((m) => thisWeek(m.date)),
                today: sameDay(date, widget.today),
                past: date.isBefore(widget.today),
                selected: picked != null && identical(entry, picked),
                onTap: entry == null
                    ? null
                    : () => setState(() => _day = _day == date ? null : date),
              );
            },
          ),
          Unfold(
            open: picked != null,
            child: Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Swap(
                value: picked?.date,
                child: picked == null
                    ? const SizedBox(width: double.infinity)
                    : Panel(
                        radius: Corners.tile,
                        padding: const EdgeInsets.all(14),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            WeatherDot(picked.level, size: 40),
                            const SizedBox(width: 13),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    moodWeather[picked.level - 1].name,
                                    style: type.row,
                                  ),
                                  Text(
                                    context.fmt.weekday(picked.date),
                                    style: type.small,
                                  ),
                                  if (picked.note.isNotEmpty)
                                    Padding(
                                      padding: const EdgeInsets.only(top: 6),
                                      child: Text(
                                        picked.note,
                                        style: type.body,
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// The commonest weather of the month, in words. The brighter one wins a tie.
  static String _observation(List<MoodEntry> entries) {
    if (entries.isEmpty) return 'Nothing written down yet';
    var best = 5;
    int count(int level) => entries.where((m) => m.level == level).length;
    for (var level = 4; level >= 1; level--) {
      if (count(level) > count(best)) best = level;
    }
    return '${moodWeather[best - 1].name} on ${count(best)} of '
        '${Fmt.count(entries.length, 'day')}';
  }
}

/// How often each kind of weather came up. It also says what each small
/// picture means.
class _Counts extends StatelessWidget {
  const _Counts(this.entries);

  final List<MoodEntry> entries;

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 16,
    runSpacing: 8,
    children: [
      for (var level = 5; level >= 1; level--)
        if (entries.where((m) => m.level == level).length case final n
            when n > 0)
          MergeSemantics(
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                WeatherDot(level, size: 20),
                const SizedBox(width: 7),
                Text(
                  '${moodWeather[level - 1].name} $n',
                  style: context.type.small,
                ),
              ],
            ),
          ),
    ],
  );
}

class _DayCell extends StatelessWidget {
  const _DayCell({
    required this.date,
    required this.entry,
    required this.roomy,
    required this.today,
    required this.past,
    required this.selected,
    required this.onTap,
  });

  final DateTime date;
  final MoodEntry? entry;

  /// Whether this week leaves room for pictures.
  final bool roomy;
  final bool today;
  final bool past;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    final entry = this.entry;
    final weekend = !isSchoolDay(date);
    return Pressable(
      onTap: onTap,
      selected: onTap == null ? null : selected,
      excludeChildSemantics: true,
      label: [
        context.fmt.weekday(date),
        if (today) 'today',
        if (entry != null) moodWeather[entry.level - 1].name,
        if (entry != null && entry.note.isNotEmpty) 'has a note',
      ].join(', '),
      dip: .88,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Column(
          children: [
            Text(
              '${date.day}',
              textScaler: MediaQuery.textScalerOf(context)
                  .clamp(maxScaleFactor: 1.3),
              style: context.type.number.copyWith(
                fontSize: 12.5,
                fontWeight: today ? FontWeight.w800 : FontWeight.w500,
                color: today || entry != null ? p.ink : p.inkFaint,
              ),
            ),
            const SizedBox(height: 3),
            if (roomy)
              AnimatedContainer(
                duration: context.motion(Motion.base),
                width: 40,
                height: 40,
                padding: const EdgeInsets.all(3),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(
                    width: 2,
                    color: today
                        ? p.sun
                        : selected
                        ? p.ink
                        : p.ink.withValues(alpha: 0),
                  ),
                ),
                child: AnimatedSwitcher(
                  duration: context.motion(Motion.slow),
                  switchInCurve: Motion.pop,
                  transitionBuilder: (child, a) =>
                      ScaleTransition(scale: a, child: child),
                  child: entry != null
                      ? WeatherDot(entry.level, key: ValueKey(entry.level))
                      : past && !weekend
                      // A school day nobody described.
                      ? Center(
                          child: Container(
                            width: 7,
                            height: 7,
                            decoration: BoxDecoration(
                              color: p.line,
                              shape: BoxShape.circle,
                            ),
                          ),
                        )
                      : const SizedBox.expand(),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
