import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../app/nav.dart';
import '../../core/core.dart';
import '../../data/data.dart';
import 'planner_add.dart';
import 'planner_row.dart';
import 'steady.dart';

/// When something on the list is due, in the order the groups are shown.
enum _When {
  overdue('Overdue'),
  today('Today'),
  tomorrow('Tomorrow'),
  week('This week'),
  later('Later');

  const _When(this.title);
  final String title;
}

/// One line on the list: the person's own task, or homework set for them.
typedef _Item = ({DateTime due, PlannerTask? task, Homework? homework});

/// A private to-do list. Students also see their homework here.
class PlannerPage extends StatefulWidget {
  const PlannerPage({super.key});

  @override
  State<PlannerPage> createState() => _PlannerPageState();
}

class _PlannerPageState extends State<PlannerPage> {
  /// Ticked, and still folding away. The store already has them as done; they
  /// keep their place here until the row has gone.
  final _leaving = <String>{};

  /// Added or brought back while the page is open, so they unfold into place.
  final _arriving = <String>{};

  bool _showDone = false;

  void _tick(PlannerTask task, {required bool done}) {
    final learning = context.read<LearningStore>();
    setState(() {
      if (done) {
        // With motion off the row moves to Done straight away.
        if (!context.calm) _leaving.add(task.id);
      } else if (!_leaving.remove(task.id)) {
        _arriving.add(task.id);
      }
    });
    learning.setTaskDone(task.id, done: done);
  }

  void _delete(PlannerTask task) {
    final learning = context.read<LearningStore>();
    setState(() {
      _leaving.remove(task.id);
      _arriving.add(task.id);
    });
    learning.removeTask(task.id);
    Toast.show(
      context,
      'Deleted from your list',
      icon: Symbols.delete_rounded,
      action: 'Undo',
      onAction: () => learning.restoreTask(task),
    );
  }

  Future<void> _edit(PlannerTask task) async {
    final learning = context.read<LearningStore>();
    final change = await editTask(context, task);
    if (change == null || !mounted) return;
    switch (change) {
      case TaskDeleted():
        _delete(task);
      case TaskChanged(:final title, :final due):
        setState(() => _arriving.add(task.id));
        learning
          ..removeTask(task.id)
          ..restoreTask(task.copyWith(title: title, due: due));
    }
  }

  @override
  Widget build(BuildContext context) {
    final me = context.watch<SessionStore>().me;
    final today = context.select((SchoolClock c) => c.today);
    final tasks = context.watch<LearningStore>().tasksFor(me.id);
    final homework = me is Student
        ? context.watch<HomeworkStore>().openFor(me.id)
        : const <Homework>[];

    final done = [
      for (final t in tasks)
        if (t.done && !_leaving.contains(t.id)) t,
    ];
    final open = <_Item>[
      for (final t in tasks)
        if (!t.done || _leaving.contains(t.id))
          (due: t.due, task: t, homework: null),
      for (final h in homework) (due: h.dueOn, task: null, homework: h),
    ]..sort(_byDue);
    final groups = {for (final w in _When.values) w: <_Item>[]};
    for (final item in open) {
      groups[_whenOf(item, today)]!.add(item);
    }

    return PageFrame(
      title: Feature.planner.title,
      subtitle: 'Only you can see this list',
      children: steady(context, [
        PlannerAdd(
          onAdd: (title, due) {
            final task = context.read<LearningStore>().addTask(
              me.id,
              title,
              due,
            );
            setState(() => _arriving.add(task.id));
          },
        ),
        Unfold(
          open: open.isEmpty,
          child: Padding(
            padding: const EdgeInsets.only(top: 12),
            // As wide as the page, or it would sit against the left edge.
            child: SizedBox(
              width: double.infinity,
              child: EmptyState(
                title: done.isEmpty ? 'Nothing on your list' : 'All done',
                message: me is Student
                    ? 'Add something above. Homework shows up here by itself.'
                    : 'Add something above and it will wait for you here.',
              ),
            ),
          ),
        ),
        // One child, so a group that empties never disturbs its neighbours.
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final MapEntry(key: time, value: items) in groups.entries)
              _Group(
                key: ValueKey(time),
                time: time,
                empty: items.isEmpty,
                rows: [
                  for (final (i, item) in items.indexed)
                    _row(context, time, item, first: i == 0),
                ],
              ),
            Unfold(
              open: open.any((i) => i.task != null),
              child: Padding(
                padding: const EdgeInsets.only(top: 14),
                child: SizedBox(
                  width: double.infinity,
                  child: Text(
                    'Tap a task to change it. Swipe it away to delete it.',
                    style: context.type.caption,
                  ),
                ),
              ),
            ),
          ],
        ),
        if (done.isNotEmpty)
          _Done(
            tasks: done,
            open: _showDone,
            onToggle: () => setState(() => _showDone = !_showDone),
            onUntick: (t) => _tick(t, done: false),
            onClear: () => _clear(done),
          ),
      ]),
    );
  }

  Widget _row(
    BuildContext context,
    _When time,
    _Item item, {
    required bool first,
  }) {
    final fmt = context.fmt;
    if (item.homework case final h?) {
      return HomeworkRow(
        h,
        key: ValueKey(h.id),
        line: !first,
        // The group already says which day, so add only what it leaves out.
        due: switch (time) {
          _When.overdue when sameDay(h.dueOn, fmt.now) =>
            'was due at ${fmt.time(h.dueOn)}',
          _When.overdue => 'was due ${fmt.dayInline(h.dueOn)}',
          _When.today || _When.tomorrow => fmt.time(h.dueOn),
          _ => fmt.day(h.dueOn),
        },
        onTap: () => context.open(Feature.homework, arg: h.id),
      );
    }
    final t = item.task!;
    return TaskRow(
      t,
      key: ValueKey(t.id),
      line: !first,
      arriving: _arriving.contains(t.id),
      leaving: _leaving.contains(t.id),
      due: switch (time) {
        _When.today || _When.tomorrow => null,
        _ => fmt.day(t.due),
      },
      onTick: (done) => _tick(t, done: done),
      onTap: () => _edit(t),
      onDelete: () => _delete(t),
      onGone: () => setState(() => _leaving.remove(t.id)),
    );
  }

  void _clear(List<PlannerTask> done) {
    final learning = context.read<LearningStore>();
    for (final t in done) {
      learning.removeTask(t.id);
    }
    Toast.show(
      context,
      '${Fmt.count(done.length, 'finished task')} cleared',
      icon: Symbols.delete_rounded,
      action: 'Undo',
      onAction: () => done.forEach(learning.restoreTask),
    );
  }

  _When _whenOf(_Item item, DateTime today) {
    final days = daysBetween(today, item.due);
    final late = item.homework?.dueOn.isBefore(context.fmt.now) ?? days < 0;
    if (late) return _When.overdue;
    return switch (days) {
      0 => _When.today,
      1 => _When.tomorrow,
      _ when days <= DateTime.sunday - today.weekday => _When.week,
      _ => _When.later,
    };
  }

  /// By day, then the person's own tasks before homework. Ties break on id, so
  /// a row that is folding away never swaps places with a neighbour.
  static int _byDue(_Item a, _Item b) {
    final day = dayOf(a.due).compareTo(dayOf(b.due));
    if (day != 0) return day;
    if ((a.task == null) != (b.task == null)) return a.task == null ? 1 : -1;
    return (a.task?.id ?? a.homework!.id).compareTo(
      b.task?.id ?? b.homework!.id,
    );
  }
}

/// A heading and its rows. It folds shut when the last row has gone.
class _Group extends StatelessWidget {
  const _Group({
    super.key,
    required this.time,
    required this.empty,
    required this.rows,
  });

  final _When time;
  final bool empty;
  final List<Widget> rows;

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Unfold(
          open: !empty,
          child: Padding(
            padding: const EdgeInsets.only(top: 26, bottom: 4),
            child: Row(
              children: [
                if (time == _When.today) ...[
                  // Today is where the sun is.
                  Container(
                    width: 13,
                    height: 13,
                    decoration: BoxDecoration(
                      color: p.sun,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 9),
                ],
                if (time == _When.overdue) ...[
                  Icon(
                    Symbols.error_rounded,
                    size: 21,
                    fill: 1,
                    color: p.badText,
                  ),
                  const SizedBox(width: 7),
                ],
                Expanded(
                  child: Semantics(
                    headingLevel: 2,
                    child: Text(
                      time.title,
                      style: context.type.title.copyWith(
                        color: time == _When.overdue ? p.badText : null,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        ...rows,
      ],
    );
  }
}

/// What has been ticked off, tucked away until someone wants to see it.
class _Done extends StatelessWidget {
  const _Done({
    required this.tasks,
    required this.open,
    required this.onToggle,
    required this.onUntick,
    required this.onClear,
  });

  final List<PlannerTask> tasks;
  final bool open;
  final VoidCallback onToggle;
  final ValueChanged<PlannerTask> onUntick;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    final type = context.type;
    return Padding(
      padding: const EdgeInsets.only(top: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Pressable(
            onTap: onToggle,
            label: open
                ? 'Hide ${tasks.length} done'
                : 'Show ${tasks.length} done',
            excludeChildSemantics: true,
            dip: .985,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 52),
              child: Row(
                children: [
                  Text('Done', style: type.title.copyWith(color: p.inkSoft)),
                  const SizedBox(width: 10),
                  DecoratedBox(
                    decoration: BoxDecoration(
                      color: p.tint(p.good),
                      borderRadius: BorderRadius.circular(99),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 11,
                        vertical: 3,
                      ),
                      child: Odometer(
                        '${tasks.length}',
                        style: type.number.copyWith(
                          fontSize: 16,
                          color: p.goodText,
                        ),
                      ),
                    ),
                  ),
                  const Spacer(),
                  AnimatedRotation(
                    turns: open ? .5 : 0,
                    duration: context.motion(Motion.base),
                    curve: Motion.enter,
                    child: Icon(Symbols.expand_more_rounded, color: p.inkFaint),
                  ),
                ],
              ),
            ),
          ),
          Unfold(
            open: open,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final (i, t) in tasks.indexed)
                  DoneRow(
                    t,
                    key: ValueKey(t.id),
                    line: i > 0,
                    onUntick: () => onUntick(t),
                  ),
                AppButton(
                  'Clear finished',
                  small: true,
                  kind: ButtonKind.plain,
                  onPressed: onClear,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
