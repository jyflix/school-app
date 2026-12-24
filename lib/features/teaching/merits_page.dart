import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../app/people.dart';
import '../../core/core.dart';
import '../../data/data.dart';
import 'helpers.dart';
import 'merit_grid.dart';
import 'merit_log.dart';
import 'merit_panel.dart';

/// One star on its way to someone, and what it is worth.
typedef _Star = ({String studentId, int points});

/// Give points to a student, or to several at once: choose faces, choose a
/// reason, and the points fly to them as stars.
class MeritsPage extends StatefulWidget {
  const MeritsPage({super.key, this.startWith});

  /// A student to begin with already chosen, or a class to show first.
  final String? startWith;

  @override
  State<MeritsPage> createState() => _MeritsPageState();
}

class _MeritsPageState extends State<MeritsPage>
    with SingleTickerProviderStateMixin {
  final _faces = <String, GlobalKey>{};
  final _button = GlobalKey();

  /// Lets the stars go one after another.
  late final _launcher = AnimationController(vsync: this)
    ..addListener(_launch)
    ..addStatusListener((s) {
      if (s.isCompleted) setState(_clear);
    });

  late String? _classId;
  Set<String> _chosen = {};
  String? _reason;

  /// Set while stars are leaving the button, so it cannot be pressed twice.
  bool _sending = false;
  List<_Star> _stars = const [];
  int _gone = 0;
  Rect? _from;
  VoidCallback? _onAllLanded;

  /// Points already given whose stars have not landed yet, by student.
  final _inAir = <String, int>{};
  final _caught = <String, int>{};

  /// The link named someone who is not at this school.
  bool _lost = false;

  @override
  void initState() {
    super.initState();
    final directory = context.read<DirectoryStore>();
    final start = widget.startWith;
    final classes = _classes(directory, context.read<TimetableStore>());
    if (directory.find(start ?? '') case final Student s) {
      _classId = s.classId;
      _chosen = {s.id};
    } else if (directory.classes.any((c) => c.id == start)) {
      _classId = start;
    } else {
      _lost = start != null;
      _classId = classes.firstOrNull?.id;
    }
    _showChosenSoon();
  }

  @override
  void dispose() {
    _launcher.dispose();
    super.dispose();
  }

  /// A teacher's own classes; every class for someone who runs the school.
  List<SchoolClass> _classes(DirectoryStore directory, TimetableStore table) {
    final me = context.read<SessionStore>().me;
    if (me.role != Role.teacher) return directory.classes;
    return [
      for (final c in teacherClasses(table, directory, me.id)) c.schoolClass,
    ];
  }

  @override
  Widget build(BuildContext context) {
    final directory = context.watch<DirectoryStore>();
    final merits = context.watch<RecognitionStore>();
    final classes = _classes(directory, context.watch<TimetableStore>());
    if (_lost) {
      return PageFrame(
        title: 'Give merits',
        children: [
          EmptyState(
            title: 'That student is not here',
            message: 'They may have left the school.',
            action: 'Choose someone else',
            onAction: () => setState(() => _lost = false),
            moment: 1.25,
          ),
        ],
      );
    }
    final classId = _classId;
    if (classId == null) {
      return const PageFrame(
        title: 'Give merits',
        children: [
          EmptyState(
            title: 'No classes yet',
            message: 'Your students appear here once you are on the timetable.',
            moment: 1.25,
          ),
        ],
      );
    }
    final shown = [
      ...classes,
      // Someone from outside this teacher's classes, opened by link or search.
      if (!classes.any((c) => c.id == classId)) directory.classById(classId),
    ];
    final students = directory.studentsIn(classId);
    final names = firstNames(students);
    return PageFrame(
      title: 'Give merits',
      actions: [
        RoundButton(
          icon: Symbols.search_rounded,
          label: 'Find a student',
          onTap: _find,
        ),
      ],
      bottom: students.isEmpty
          ? null
          : IgnorePointer(
              ignoring: _sending,
              child: MeritPanel(
                names: [
                  for (final s in students)
                    if (_chosen.contains(s.id)) names[s.id]!,
                ],
                reason: _reason,
                buttonKey: _button,
                onReason: (r) => setState(() => _reason = r),
                onAll: () =>
                    setState(() => _chosen = {for (final s in students) s.id}),
                onClear: () => setState(_clear),
                onGive: () => _give(students, names),
                onSettled: _showChosen,
              ),
            ),
      children: [
        if (shown.length > 1)
          Padding(
            padding: const EdgeInsets.only(bottom: 16),
            child: Choices(
              // A whole school of classes slides sideways instead.
              wrap: shown.length <= 12,
              options: [for (final c in shown) (c.id, c.id)],
              value: classId,
              onChanged: (id) => setState(() {
                _clear();
                _classId = id;
              }),
            ),
          ),
        if (students.isEmpty)
          EmptyState(
            title: 'Nobody in $classId yet',
            message: 'Students appear here when the office enrols them.',
            compact: true,
          )
        else
          Reveal(
            key: ValueKey(classId),
            child: MeritGrid(
              students: students,
              points: (id) => merits.pointsOf(id) - (_inAir[id] ?? 0),
              chosen: {..._chosen, ..._inAir.keys},
              caught: _caught,
              faceKey: (id) => _faces.putIfAbsent(id, GlobalKey.new),
              onTap: (s) {
                setState(() {
                  if (!_chosen.remove(s.id)) _chosen.add(s.id);
                });
                if (context.calm) _showChosenSoon();
              },
            ),
          ),
        const MeritLog(),
      ],
    );
  }

  void _clear() {
    _chosen = {};
    _reason = null;
    _sending = false;
  }

  Future<void> _find() async {
    final s = await pickStudent(context);
    if (s == null || !mounted) return;
    setState(() {
      _clear();
      _classId = s.classId;
      _chosen = {s.id};
    });
    _showChosenSoon();
  }

  /// Once this frame is laid out.
  void _showChosenSoon() => WidgetsBinding.instance.addPostFrameCallback((_) {
    if (mounted) _showChosen();
  });

  /// The panel may have grown over the face that was just tapped.
  void _showChosen() {
    final last = _faces[_chosen.lastOrNull]?.currentContext;
    if (last == null || !last.mounted) return;
    unawaited(
      Scrollable.ensureVisible(
        last,
        duration: context.motion(Motion.base),
        curve: Motion.enter,
        alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtEnd,
      ),
    );
  }

  // Giving -------------------------------------------------------------------

  void _give(List<Student> students, Map<String, String> names) {
    final store = context.read<RecognitionStore>();
    final me = context.read<SessionStore>().me.id;
    final chosen = [
      for (final s in students)
        if (_chosen.contains(s.id)) s.id,
    ];
    final points = RecognitionStore.reasons[_reason]!;
    final before = {for (final m in store.givenBy(me)) m.id};
    for (final id in chosen) {
      store.award(studentId: id, givenBy: me, points: points, reason: _reason!);
    }
    final given = [
      for (final m in store.givenBy(me))
        if (!before.contains(m.id)) m.id,
    ];
    final who = chosen.length < 3
        ? Fmt.list([for (final id in chosen) names[id]!])
        : Fmt.count(chosen.length, 'student');
    final amount =
        '${Fmt.count(points.abs(), 'point')}${chosen.length > 1 ? ' each' : ''}';
    void done() {
      Haptic.success(context);
      Toast.show(
        context,
        points > 0 ? '$who got $amount' : '$who lost $amount',
        icon: Symbols.star_rounded,
        action: 'Undo',
        onAction: () => given.forEach(store.undoAward),
      );
    }

    _from = rectOf(_button);
    if (points < 0 || context.calm || _from == null) {
      setState(_clear);
      return done();
    }
    _stars = _share(chosen, points);
    _onAllLanded = done;
    _gone = 0;
    setState(() {
      _sending = true;
      for (final id in chosen) {
        _inAir[id] = (_inAir[id] ?? 0) + points;
      }
    });
    _launcher
      ..duration = Duration(milliseconds: math.min(900, _stars.length * 80))
      ..forward(from: 0);
  }

  /// A star for every point when it is for one or two people, fewer each when
  /// it is for a crowd. Everyone gets their first star before anyone gets
  /// their second.
  static List<_Star> _share(List<String> students, int points) {
    final each = switch (students.length) {
      1 => points,
      2 || 3 => math.min(points, 3),
      < 9 => 2,
      _ => 1,
    };
    return [
      for (var i = 0; i < each; i++)
        for (final id in students)
          (
            studentId: id,
            points: points * (i + 1) ~/ each - points * i ~/ each,
          ),
    ];
  }

  void _launch() {
    final due = (_launcher.value * _stars.length).floor();
    while (_gone < _stars.length && _gone <= due) {
      _fly(_stars[_gone], _gone, _stars.length);
      _gone++;
    }
  }

  void _fly(_Star star, int i, int total) {
    final landed = _onAllLanded!;
    final place = rectOf(_faces[star.studentId]!);
    final student = context.read<DirectoryStore>().student(star.studentId);
    void land() {
      if (!mounted) return;
      Haptic.tick(context);
      setState(() {
        final left = _inAir[star.studentId]! - star.points;
        left == 0
            ? _inAir.remove(star.studentId)
            : _inAir[star.studentId] = left;
        _caught.update(star.studentId, (n) => n + 1, ifAbsent: () => 1);
      });
      if (i == total - 1) landed();
    }

    if (place == null) return land();
    // Spread along the button, so they rise like a fountain and not a queue.
    final spread = ((i * 5) % 7 - 3) / 3;
    final from = _from!.center.translate(spread * _from!.width * .22, 0);
    unawaited(
      flyTo(
        context,
        from: Rect.fromCenter(center: from, width: 52, height: 52),
        to: Rect.fromCenter(
          center: MeritGrid.faceIn(place),
          width: 30,
          height: 30,
        ),
        duration: Duration(milliseconds: 680 + (i % 3) * 40),
        lift: 70 + (i % 4) * 26,
        spin: spread * .5,
        child: FittedBox(
          child: MeritStar(color: student.house.color, cutOut: true),
        ),
      ).then((_) => land()),
    );
  }
}
