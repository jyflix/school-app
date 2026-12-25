import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../core/core.dart';
import '../../data/data.dart';

/// One student and their mark. The row being typed into is lit, and a mark
/// drops into its box when it lands.
class MarkRow extends StatelessWidget {
  const MarkRow({
    super.key,
    required this.student,
    required this.mark,
    required this.maxMarks,
    required this.typing,
    required this.landing,
    required this.shake,
    this.note,
    required this.onTap,
  });

  final Student student;
  final double? mark;
  final int maxMarks;

  /// What has been typed so far, or null when another row is being filled in.
  final String? typing;

  /// Changes each time a mark lands here. Zero for rows left alone.
  final int landing;

  /// How many digits have been refused here.
  final int shake;

  /// Shown under the name while there is no mark, such as why it is missing.
  final String? note;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    final type = context.type;
    final scaler = MediaQuery.textScalerOf(context);
    final selected = typing != null;
    final shown = selected && typing!.isNotEmpty
        ? typing!
        : mark == null
        ? null
        : Fmt.score(mark!);
    return Pressable(
      onTap: onTap,
      dip: .985,
      selected: selected,
      label: [
        student.name,
        mark == null ? 'no mark yet' : '${Fmt.score(mark!)} out of $maxMarks',
        ?note,
      ].join(', '),
      excludeChildSemantics: true,
      child: AnimatedContainer(
        duration: context.motion(Motion.base),
        curve: Motion.enter,
        margin: const EdgeInsets.symmetric(vertical: 1),
        padding: const EdgeInsets.fromLTRB(10, 7, 8, 7),
        decoration: BoxDecoration(
          color: selected ? p.wash : p.wash.withValues(alpha: 0),
          borderRadius: BorderRadius.circular(Corners.tile),
        ),
        child: Row(
          children: [
            // On a narrow screen with large text, the name needs the room more.
            if (MediaQuery.widthOf(context) / scaler.scale(1) > 230) ...[
              Avatar(student, size: 38),
              const SizedBox(width: 12),
            ],
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(student.name, style: type.row),
                  if (note != null) Text(note!, style: type.small),
                ],
              ),
            ),
            const SizedBox(width: 10),
            Shake(
              trigger: shake,
              child: AnimatedContainer(
                duration: context.motion(Motion.base),
                curve: Motion.enter,
                width: scaler.scale(40) + 18,
                constraints: const BoxConstraints(minHeight: 40),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: selected ? p.raised : p.surface,
                  borderRadius: BorderRadius.circular(11),
                  border: Border.all(
                    color: selected ? p.accent : p.accent.withValues(alpha: 0),
                    width: 2,
                  ),
                ),
                child: Landing(
                  landing,
                  child: selected && typing!.isEmpty && mark == null
                      ? const _Caret()
                      : Text(
                          shown ?? '',
                          style: type.number.copyWith(
                            color: selected && typing!.isEmpty
                                ? p.inkFaint
                                : p.ink,
                          ),
                        ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Where the next digit will go.
class _Caret extends StatelessWidget {
  const _Caret();

  @override
  Widget build(BuildContext context) => Loop(
    period: const Duration(milliseconds: 1100),
    builder: (context, t, _) => Opacity(
      opacity: t < .55 ? 1 : .15,
      child: Container(
        width: 2.4,
        height: 22,
        decoration: BoxDecoration(
          color: context.colors.accent,
          borderRadius: BorderRadius.circular(2),
        ),
      ),
    ),
  );
}

/// Drops its child into place with a small bounce whenever [drop] changes.
class Landing extends StatefulWidget {
  const Landing(this.drop, {super.key, required this.child});

  final int drop;
  final Widget child;

  @override
  State<Landing> createState() => _LandingState();
}

class _LandingState extends State<Landing> with SingleTickerProviderStateMixin {
  late final _controller = AnimationController(
    vsync: this,
    duration: Motion.slow,
    value: 1,
  );

  @override
  void didUpdateWidget(Landing old) {
    super.didUpdateWidget(old);
    if (widget.drop != old.drop && widget.drop != 0 && !context.calm) {
      _controller.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _controller,
    child: widget.child,
    builder: (context, child) {
      final t = Motion.pop.transform(_controller.value);
      return Transform.translate(
        offset: Offset(0, (1 - t) * -16),
        child: Transform.scale(scale: 1 + (1 - t) * .5, child: child),
      );
    },
  );
}

/// How many marks fall in each stretch of the scale.
class MarkSpread extends StatelessWidget {
  const MarkSpread({
    super.key,
    required this.marks,
    required this.maxMarks,
    this.grown = 0,
  });

  final Iterable<double> marks;
  final int maxMarks;

  /// The bars grow from the ground again whenever this changes.
  final int grown;

  static const _bands = [
    ('<50', 0),
    ('50s', 50),
    ('60s', 60),
    ('70s', 70),
    ('80s', 80),
    ('90+', 90),
  ];

  @override
  Widget build(BuildContext context) {
    final counts = List.filled(_bands.length, 0);
    for (final m in marks) {
      final percent = m / maxMarks * 100;
      counts[_bands.lastIndexWhere((b) => percent >= b.$2)]++;
    }
    final labels = [for (final b in _bands) b.$1];
    final series = [
      ChartSeries('Students', [
        for (final n in counts) n.toDouble(),
      ], color: context.colors.accent),
    ];
    String students(double v) => Fmt.count(v.round(), 'student');
    return ChartFrame(
      title: 'How the marks are spread',
      subtitle: maxMarks == 100 ? null : 'As a percentage of $maxMarks',
      labels: labels,
      series: series,
      format: students,
      child: BarChart(
        key: ValueKey(grown),
        labels: labels,
        series: series,
        format: students,
        axisFormat: (v) => '${v.round()}',
        // In fours, so the axis never lands on half a student.
        high: math.max(1, (counts.reduce(math.max) / 4).ceil()) * 4,
        height: 140,
      ),
    );
  }
}

/// The foot of the gradebook while marks are being typed: who is next, what
/// has been typed, how the class average moves, and the keys.
class MarkKeypad extends StatelessWidget {
  const MarkKeypad({
    super.key,
    required this.student,
    required this.typed,
    required this.maxMarks,
    required this.average,
    required this.left,
    required this.shake,
    required this.problem,
    required this.onKey,
    required this.onBack,
    required this.onAbsent,
    required this.onNext,
  });

  final Student student;
  final String typed;
  final int maxMarks;

  /// Null until the first mark is in.
  final String? average;
  final int left;

  /// Changes each time a digit is refused.
  final int shake;

  /// Why the last digit was refused.
  final String? problem;
  final ValueChanged<String> onKey;
  final VoidCallback onBack;
  final VoidCallback onAbsent;
  final VoidCallback onNext;

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    final type = context.type;
    final height = MediaQuery.heightOf(context);
    final digits = Shake(
      trigger: shake,
      child: Text.rich(
        TextSpan(
          text: typed.isEmpty ? '' : typed,
          style: type.figure.copyWith(fontSize: 32, height: 1.1),
          children: [
            TextSpan(
              text: typed.isEmpty ? 'of $maxMarks' : ' of $maxMarks',
              style: type.small,
            ),
          ],
        ),
      ),
    );
    return Reveal(
      from: const Offset(0, 70),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Swap(
                      value: student.id,
                      child: FitText(student.name, style: type.heading),
                    ),
                    problem == null
                        ? _progress(context)
                        : Text(
                            problem!,
                            style: type.small.copyWith(color: p.badText),
                          ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              digits,
              const SizedBox(width: 12),
              RoundButton(
                icon: Symbols.arrow_downward_rounded,
                label: 'Next student',
                color: p.onAccent,
                background: p.accent,
                onTap: onNext,
              ),
            ],
          ),
          const SizedBox(height: 8),
          Keypad(
            onKey: onKey,
            onBack: onBack,
            extra: 'Absent',
            onExtra: onAbsent,
            keyHeight: height < 640
                ? 44
                : height < 800
                ? 48
                : 54,
          ),
        ],
      ),
    );
  }

  Widget _progress(BuildContext context) {
    final style = context.type.small;
    return Wrap(
      spacing: 4,
      children: [
        if (average != null)
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(
              children: [
                Text('Average ', style: style),
                Odometer(
                  average!,
                  style: style.copyWith(color: context.colors.ink),
                ),
                Text(',', style: style),
              ],
            ),
          ),
        Text('$left left', style: style),
      ],
    );
  }
}
