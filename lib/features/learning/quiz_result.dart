import 'package:material_ui/material_ui.dart';

import '../../core/core.dart';
import '../../data/data.dart';
import 'quizzes.dart';
import 'study_mark.dart';

/// How a quiz went: the score counts up one answer at a time, then every
/// question to look back on.
class QuizResult extends StatefulWidget {
  const QuizResult(
    this.quiz,
    this.answers, {
    super.key,
    required this.before,
    required this.onAgain,
    this.practice = false,
  });

  final Quiz quiz;
  final List<int> answers;

  /// The student's best score before this try, if there was one.
  final int? before;
  final VoidCallback onAgain;
  final bool practice;

  @override
  State<QuizResult> createState() => _QuizResultState();
}

class _QuizResultState extends State<QuizResult> {
  int _burst = 0;

  @override
  Widget build(BuildContext context) {
    final quiz = widget.quiz;
    final marks = marksOf(quiz, widget.answers);
    final right = marks.where((m) => m).length;
    final before = widget.before;
    final celebrate =
        !widget.practice &&
        (right == marks.length || (before != null && right > before));
    return Stack(
      children: [
        PageFrame(
          title: quiz.title,
          bottom: Row(
            spacing: 10,
            children: [
              Expanded(
                child: AppButton(
                  'Try again',
                  wide: true,
                  kind: ButtonKind.soft,
                  onPressed: widget.onAgain,
                ),
              ),
              Expanded(
                child: AppButton(
                  'Done',
                  wide: true,
                  onPressed: () => Navigator.pop(context),
                ),
              ),
            ],
          ),
          children: [
            _Score(
              marks,
              message: _message(marks, before),
              onCounted: () {
                if (celebrate) {
                  Haptic.success(context);
                  setState(() => _burst++);
                }
              },
            ),
            Section(
              title: 'Every question',
              child: QuizReview(quiz, widget.answers),
            ),
          ],
        ),
        Positioned.fill(child: Confetti(burst: _burst)),
      ],
    );
  }

  String _message(List<bool> marks, int? before) {
    final right = marks.where((m) => m).length;
    final late = widget.answers.where((a) => a < 0).length;
    final how = switch (right) {
      _ when right == marks.length => 'Full marks. Every one of them right.',
      _ when before != null && right > before => 'A new best, up from $before.',
      _ when before != null && right == before =>
        'The same as your best so far.',
      _ when before != null => 'Your best is still $before.',
      _ when right * 5 >= marks.length * 4 => 'A strong first try.',
      _ when right * 2 > marks.length => 'More right than wrong.',
      _ when right * 2 == marks.length => 'Half of them right.',
      _ => 'A start. Look through the answers, then have another go.',
    };
    return late == 0
        ? how
        : '$how The time ran out on ${Fmt.count(late, 'question')}.';
  }
}

/// The big number, going up as each right answer turns over.
class _Score extends StatefulWidget {
  const _Score(this.marks, {required this.message, this.onCounted});

  final List<bool> marks;
  final String message;
  final VoidCallback? onCounted;

  @override
  State<_Score> createState() => _ScoreState();
}

class _ScoreState extends State<_Score> with SingleTickerProviderStateMixin {
  static const _wait = Duration(milliseconds: 420);
  static const _each = Duration(milliseconds: 170);

  late final _count =
      AnimationController(
          vsync: this,
          duration: _wait + _each * widget.marks.length,
        )
        ..addListener(_tick)
        ..addStatusListener((s) {
          if (s.isCompleted) widget.onCounted?.call();
        });

  /// How many answers have turned over so far.
  int _shown = 0;
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (context.calm) {
      _shown = widget.marks.length;
    } else {
      _count.forward();
    }
  }

  void _tick() {
    final since = _count.duration! * _count.value - _wait;
    final shown = (since.inMicroseconds / _each.inMicroseconds).ceil().clamp(
      0,
      widget.marks.length,
    );
    if (shown == _shown) return;
    if (shown > 0 && widget.marks[shown - 1]) Haptic.tick(context);
    setState(() => _shown = shown);
  }

  @override
  void dispose() {
    _count.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    final type = context.type;
    final total = widget.marks.length;
    final right = widget.marks.take(_shown).where((m) => m).length;
    final all = widget.marks.where((m) => m).length;
    final counted = _shown == total;
    return Panel(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Semantics(
            label: '$all of $total right',
            excludeSemantics: true,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                Odometer('$right', style: type.figure.copyWith(fontSize: 84)),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    'of $total right',
                    style: type.title.copyWith(color: p.inkSoft),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 9,
            runSpacing: 9,
            children: [
              for (final (i, mark) in widget.marks.indexed)
                AnswerDot(
                  number: i + 1,
                  right: i < _shown ? mark : null,
                  size: 34,
                  animated: true,
                ),
            ],
          ),
          const SizedBox(height: 16),
          AnimatedOpacity(
            opacity: counted ? 1 : 0,
            duration: context.motion(Motion.base),
            child: Text(widget.message, style: type.body),
          ),
        ],
      ),
    );
  }
}

/// An earlier try, to look through again.
class QuizLookBack extends StatelessWidget {
  const QuizLookBack(this.quiz, this.attempt, {super.key});

  final Quiz quiz;
  final QuizAttempt attempt;

  @override
  Widget build(BuildContext context) => PageFrame(
    title: '${attempt.correct} of ${quiz.questions.length} right',
    subtitle: '${quiz.title}, ${context.fmt.dayTimeInline(attempt.finishedAt)}',
    children: [QuizReview(quiz, attempt.answers)],
  );
}

/// Every question with the answer given and the right one.
class QuizReview extends StatelessWidget {
  const QuizReview(this.quiz, this.answers, {super.key});

  final Quiz quiz;
  final List<int> answers;

  @override
  Widget build(BuildContext context) {
    final type = context.type;
    final p = context.colors;
    return Rows(
      children: [
        for (final (i, q) in quiz.questions.indexed)
          MergeSemantics(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 15),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  AnswerDot(number: i + 1, right: _given(i) == q.answer),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(q.prompt, style: type.row),
                        const SizedBox(height: 5),
                        if (_given(i) != q.answer)
                          Text(
                            _given(i) < 0 || _given(i) >= q.options.length
                                ? 'The time ran out'
                                : 'You said: ${q.options[_given(i)]}',
                            style: type.small.copyWith(color: p.badText),
                          ),
                        Text(
                          _given(i) == q.answer
                              ? q.options[q.answer]
                              : 'Right answer: ${q.options[q.answer]}',
                          style: type.small.copyWith(
                            color: p.goodText,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        if (q.why.isNotEmpty) ...[
                          const SizedBox(height: 4),
                          Text(q.why, style: type.small),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }

  int _given(int i) => i < answers.length ? answers[i] : -1;
}
