import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../app/child_switch.dart';
import '../../app/nav.dart';
import '../../core/core.dart';
import '../../data/data.dart';
import 'fit.dart';
import 'merit_list.dart';
import 'pin.dart';
import 'pin_viewer.dart';
import 'steady.dart';
import 'student_scope.dart';

/// A student's badges, pinned to a felt board, with the ones still being made
/// and the merit points below.
class BadgesPage extends StatelessWidget {
  const BadgesPage({super.key, this.studentId});

  final String? studentId;

  @override
  Widget build(BuildContext context) => StudentScope(
    id: studentId,
    title: Feature.achievements.title,
    builder: (context, student) => _Badges(student),
  );
}

class _Badges extends StatelessWidget {
  const _Badges(this.student);

  final Student student;

  @override
  Widget build(BuildContext context) {
    final session = context.watch<SessionStore>();
    // Badges are worked out from what is in these stores.
    context
      ..watch<AttendanceStore>()
      ..watch<HomeworkStore>()
      ..watch<ExamStore>()
      ..watch<LearningStore>()
      ..watch<LibraryStore>()
      ..watch<CommunityStore>();
    final awards = context.watch<RecognitionStore>().badgesFor(student.id);
    final earned = awards.where((a) => a.earned).toList();
    final making = awards.where((a) => !a.earned).toList();
    return PageFrame(
      title: Feature.achievements.title,
      subtitle: session.role.isStaff ? student.name : null,
      children: steady(context, [
        if (session.role == Role.parent) const ChildSwitch(),
        PinBoard(
          key: ValueKey(student.id),
          student: student,
          earned: earned,
          total: awards.length,
        ),
        if (making.isNotEmpty)
          Section(
            title: 'Still to earn',
            child: Rows(
              indent: 82,
              children: [for (final a in making) _Making(a, student: student)],
            ),
          ),
        MeritList(student),
      ]),
    );
  }
}

/// How far along a badge is, in its own words.
String progressWords(Award a) {
  if (a.goal == 1) return 'Not yet';
  final now = a.current, goal = a.goal;
  return switch (a.id) {
    'sunrise' => '$now of $goal days',
    'steady' => '$now of $goal on time',
    'quiz' => '$now of $goal quizzes',
    'focus' => '${glue(Fmt.minutes(now))} of ${glue(Fmt.minutes(goal))}',
    'reader' => '$now of $goal books',
    'kind' => '$now of $goal times',
    'club' => '$now of $goal clubs',
    'curious' => '$now of $goal questions',
    'highnoon' => now == 0 ? 'No exam results yet' : 'Best so far $now%',
    'hundred' => '$now of $goal points',
    _ => '$now of $goal',
  };
}

class _Making extends StatelessWidget {
  const _Making(this.award, {required this.student});

  final Award award;
  final Student student;

  @override
  Widget build(BuildContext context) => RowTile(
    leading: ExcludeSemantics(
      child: Hero(
        tag: pinTag(award.id),
        child: Pin(award.id, size: 68, progress: math.min(award.progress, .99)),
      ),
    ),
    title: award.name,
    subtitleWidget: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(award.how, style: context.type.small),
        Text(
          progressWords(award),
          style: context.type.small.copyWith(
            color: context.colors.ink,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    ),
    onTap: () => showPin(context, award, student),
  );
}

/// Earned badges on felt. Light passes over them once when they arrive, and
/// holding one tilts it.
class PinBoard extends StatefulWidget {
  const PinBoard({
    super.key,
    required this.student,
    required this.earned,
    required this.total,
  });

  final Student student;
  final List<Award> earned;
  final int total;

  @override
  State<PinBoard> createState() => _PinBoardState();
}

class _PinBoardState extends State<PinBoard>
    with SingleTickerProviderStateMixin {
  late final _light = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2300),
  );
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    context.calm ? _light.value = 1 : _light.forward();
  }

  @override
  void dispose() {
    _light.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    final type = context.type;
    final earned = widget.earned;
    return CustomPaint(
      painter: _Felt(p.hill, Colors.white.withValues(alpha: .3)),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 22, 20, 22),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              '${earned.length} of ${widget.total} earned',
              style: type.title.copyWith(color: Colors.white),
            ),
            const SizedBox(height: 3),
            Text(
              earned.isEmpty
                  ? 'The first one gets pinned here.'
                  : 'Hold one and move your finger to tilt it.',
              style: type.small.copyWith(
                color: Colors.white.withValues(alpha: .86),
              ),
            ),
            if (earned.isNotEmpty) ...[
              const SizedBox(height: 20),
              LayoutBuilder(
                builder: (context, box) {
                  final across = math.max(2, (box.maxWidth / 124).round());
                  final width = box.maxWidth / across;
                  return Wrap(
                    runSpacing: 18,
                    children: [
                      for (final (i, a) in earned.indexed)
                        SizedBox(
                          width: width,
                          child: _Pinned(
                            a,
                            size: math.min(94, width - 12),
                            light: _passing(i % across, i ~/ across),
                            // Pinned by hand, so never quite straight.
                            lean: const [-.05, .035, -.02, .055, -.04][i % 5],
                            onOpen: () => showPin(context, a, widget.student),
                          ),
                        ),
                    ],
                  );
                },
              ),
            ],
          ],
        ),
      ),
    );
  }

  /// One light crosses the whole board, so each pin has it a little later than
  /// the one above and to the left.
  Animation<double> _passing(int column, int row) {
    final start = math.min(.24 + column * .1 + row * .13, .62);
    return CurvedAnimation(
      parent: _light,
      curve: Interval(start, math.min(1, start + .38)),
    );
  }
}

class _Pinned extends StatefulWidget {
  const _Pinned(
    this.award, {
    required this.size,
    required this.light,
    required this.lean,
    required this.onOpen,
  });

  final Award award;
  final double size;
  final Animation<double> light;
  final double lean;
  final VoidCallback onOpen;

  @override
  State<_Pinned> createState() => _PinnedState();
}

class _PinnedState extends State<_Pinned> with SingleTickerProviderStateMixin {
  late final _tilt = Tilt(this);

  @override
  void dispose() {
    _tilt.dispose();
    super.dispose();
  }

  /// Leans the pin towards a finger at [at], measured from its corner.
  void _hold(Offset at) {
    final middle = Offset(context.size!.width / 2, widget.size / 2);
    _tilt.lean((at - middle) / (widget.size * .6), still: context.calm);
  }

  void _letGo() => _tilt.lean(Offset.zero, still: context.calm);

  @override
  Widget build(BuildContext context) => GestureDetector(
    excludeFromSemantics: true,
    onLongPressStart: (d) {
      Haptic.tick(context);
      _hold(d.localPosition);
    },
    onLongPressMoveUpdate: (d) => _hold(d.localPosition),
    onLongPressEnd: (_) => _letGo(),
    onLongPressCancel: _letGo,
    child: Pressable(
      onTap: widget.onOpen,
      label: '${widget.award.name}, earned',
      excludeChildSemantics: true,
      child: Column(
        children: [
          Transform.rotate(
            angle: widget.lean,
            child: Hero(
              tag: pinTag(widget.award.id),
              child: Pin(
                widget.award.id,
                size: widget.size,
                tilt: _tilt,
                sweep: widget.light,
              ),
            ),
          ),
          const SizedBox(height: 7),
          Text(
            widget.award.name,
            textAlign: TextAlign.center,
            style: context.type.small.copyWith(
              color: Colors.white,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    ),
  );
}

/// A piece of felt with a running stitch around its edge.
class _Felt extends CustomPainter {
  const _Felt(this.color, this.stitch);

  final Color color;
  final Color stitch;

  @override
  void paint(Canvas canvas, Size size) {
    final box = Offset.zero & size;
    canvas.drawRRect(
      RRect.fromRectAndRadius(box, const Radius.circular(Corners.panel)),
      Paint()..color = color,
    );
    final seam = Path()
      ..addRRect(
        RRect.fromRectAndRadius(
          box.deflate(8),
          const Radius.circular(Corners.panel - 7),
        ),
      );
    final thread = Paint()
      ..color = stitch
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 1.6;
    for (final metric in seam.computeMetrics()) {
      final step = metric.length / (metric.length / 12).round();
      for (var at = 0.0; at < metric.length; at += step) {
        canvas.drawPath(metric.extractPath(at, at + step * .55), thread);
      }
    }
  }

  @override
  bool shouldRepaint(_Felt old) => old.color != color || old.stitch != stitch;
}
