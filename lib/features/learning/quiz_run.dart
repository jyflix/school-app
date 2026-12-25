import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/core.dart';
import '../../data/data.dart';
import 'quiz_option.dart';
import 'quiz_result.dart';
import 'quiz_verdict.dart';
import 'time_ring.dart';

/// A quiz, full screen, one question at a time against the clock.
class QuizRun extends StatefulWidget {
  const QuizRun(this.quiz, {super.key, this.practice = false});

  final Quiz quiz;

  /// A teacher trying their own quiz. Nothing is saved.
  final bool practice;

  @override
  State<QuizRun> createState() => _QuizRunState();
}

class _QuizRunState extends State<QuizRun> with TickerProviderStateMixin {
  late final _time =
      AnimationController(
        vsync: this,
        duration: Duration(seconds: _quiz.secondsPerQuestion),
        // A countdown, not decoration. Left to itself it would run twenty times
        // too fast on phones that have animations switched off.
        animationBehavior: AnimationBehavior.preserve,
      )..addStatusListener((s) {
        if (s.isCompleted) _lock(-1);
      });

  /// Lifts the verdict up from the bottom of the screen.
  late final _verdict = AnimationController(vsync: this, duration: Motion.slow)
    ..addStatusListener((s) {
      if (s.isCompleted) _showAnswer();
    });

  /// Something else is under the finger after every step, so the second half of
  /// a double tap must not count. This takes time a person needs, so it runs in
  /// full with animations off.
  late final _pause = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 400),
    animationBehavior: AnimationBehavior.preserve,
  );

  final _scroll = ScrollController();

  /// Where the right option of each question is. One each, because the last
  /// question is still fading out while the next one arrives.
  late List<GlobalKey> _rightOptions = _newKeys();
  final _answers = <int>[];
  int _index = 0;

  /// The option chosen for this question, -1 when time ran out, or null while
  /// it is still open.
  int? _choice;

  /// Set once every question is answered.
  ({int? before})? _done;

  /// Counts runs, so that trying again starts everything afresh.
  int _round = 0;

  Quiz get _quiz => widget.quiz;
  QuizQuestion get _question => _quiz.questions[_index];
  bool get _isLast => _index == _quiz.questions.length - 1;
  List<GlobalKey> _newKeys() => [for (final _ in _quiz.questions) GlobalKey()];

  @override
  void initState() {
    super.initState();
    _time.forward();
  }

  @override
  void dispose() {
    _time.dispose();
    _verdict.dispose();
    _pause.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _lock(int choice) {
    if (_choice != null) return;
    _time.stop();
    _pause.forward(from: 0);
    setState(() {
      _choice = choice;
      _answers.add(choice);
    });
    choice == _question.answer ? Haptic.success(context) : Haptic.warn(context);
    context.calm ? _verdict.value = 1 : _verdict.forward();
  }

  /// The verdict takes up room, so make sure it did not cover the answer.
  void _showAnswer() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final option = _rightOptions[_index].currentContext?.findRenderObject();
      if (!mounted || option == null || _choice == null) return;
      option.showOnScreen(
        rect: option.paintBounds.inflate(12),
        duration: context.motion(Motion.slow),
        curve: Motion.enter,
      );
    });
  }

  void _next() {
    _pause.forward(from: 0);
    if (_isLast) return _finish();
    _verdict.value = 0;
    if (_scroll.hasClients) _scroll.jumpTo(0);
    setState(() {
      _index++;
      _choice = null;
    });
    _time.forward(from: 0);
  }

  void _finish() {
    final learning = context.read<LearningStore>();
    final me = context.read<SessionStore>().me;
    final before = learning.bestAttempt(_quiz.id, me.id)?.correct;
    if (!widget.practice) {
      learning.finishQuiz(_quiz.id, me.id, List.unmodifiable(_answers));
    }
    setState(() => _done = (before: before));
  }

  void _again() {
    _pause.forward(from: 0);
    _verdict.value = 0;
    setState(() {
      _round++;
      _index = 0;
      _choice = null;
      _done = null;
      _answers.clear();
      _rightOptions = _newKeys();
    });
    _time.forward(from: 0);
  }

  Future<void> _leave() async {
    // The sheet hides the question, so the clock waits.
    _time.stop();
    final go = await confirm(
      context,
      title: 'Leave this quiz?',
      message: widget.practice
          ? 'You can try it again at any time.'
          : 'Your answers so far will not be saved.',
      action: 'Leave',
      cancel: 'Keep going',
      danger: true,
    );
    if (!mounted) return;
    if (go) return Navigator.pop(context);
    if (_choice == null) _time.forward();
  }

  @override
  Widget build(BuildContext context) {
    final done = _done;
    return PopScope(
      canPop: done != null,
      onPopInvokedWithResult: (popped, _) {
        if (!popped) _leave();
      },
      child: AnimatedBuilder(
        animation: _pause,
        builder: (context, child) =>
            IgnorePointer(ignoring: _pause.isAnimating, child: child),
        child: AnimatedSwitcher(
          duration: context.motion(Motion.base),
          transitionBuilder: crossFade,
          child: done == null
              ? KeyedSubtree(key: ValueKey(_round), child: _run(context))
              : QuizResult(
                  _quiz,
                  List.of(_answers),
                  before: done.before,
                  practice: widget.practice,
                  onAgain: _again,
                ),
        ),
      ),
    );
  }

  Widget _run(BuildContext context) {
    final p = context.colors;
    final count = _quiz.questions.length;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: overlayFor(p.brightness),
      child: Scaffold(
        backgroundColor: p.canvas,
        body: Column(
          children: [
            SafeArea(
              bottom: false,
              child: Column(
                children: [
                  ProgressLine(
                    _answers.length / count,
                    height: 5,
                    label: 'Questions answered',
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(8, 6, 20, 0),
                    child: Row(
                      children: [
                        RoundButton(
                          icon: Symbols.close_rounded,
                          label: 'Leave the quiz',
                          onTap: _leave,
                        ),
                        const SizedBox(width: 4),
                        Expanded(
                          child: Text(
                            _quiz.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: context.type.small,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Text(
                          '${_index + 1} of $count',
                          style: context.type.number.copyWith(fontSize: 16),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            Expanded(child: _questionArea(context)),
            SizeTransition(
              sizeFactor: _verdict.drive(CurveTween(curve: Motion.enter)),
              alignment: AlignmentDirectional.topStart,
              child: _choice == null
                  ? const SizedBox(width: double.infinity)
                  : QuizVerdict(
                      question: _question,
                      choice: _choice!,
                      next: _isLast ? 'See how you did' : 'Next',
                      onNext: _next,
                    ),
            ),
          ],
        ),
      ),
    );
  }

  /// The ring stays where it is from question to question. What is under it
  /// changes.
  Widget _questionArea(BuildContext context) => LayoutBuilder(
    builder: (context, box) => SingleChildScrollView(
      controller: _scroll,
      padding: EdgeInsets.fromLTRB(
        PageFrame.margin(context),
        8,
        PageFrame.margin(context),
        28,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: RepaintBoundary(
              child: TimeRing(
                number: _index + 1,
                seconds: _quiz.secondsPerQuestion,
                time: _time,
                running: _choice == null,
                // Short screens keep more room for the answers.
                size: box.maxHeight < 420 ? 76 : 108,
              ),
            ),
          ),
          const SizedBox(height: 18),
          AnimatedSwitcher(
            duration: context.motion(Motion.quick),
            transitionBuilder: crossFade,
            layoutBuilder: (current, old) => Stack(
              alignment: Alignment.topCenter,
              children: [...old, ?current],
            ),
            child: _QuestionView(
              key: ValueKey(_index),
              question: _question,
              choice: _choice,
              rightKey: _rightOptions[_index],
              onChoose: _lock,
            ),
          ),
        ],
      ),
    ),
  );
}

/// The words of a question and the answers to choose from.
class _QuestionView extends StatelessWidget {
  const _QuestionView({
    super.key,
    required this.question,
    required this.choice,
    required this.rightKey,
    required this.onChoose,
  });

  final QuizQuestion question;
  final int? choice;
  final GlobalKey rightKey;
  final ValueChanged<int> onChoose;

  @override
  Widget build(BuildContext context) {
    final choice = this.choice;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Reveal(
          child: Semantics(
            header: true,
            child: Text(
              question.prompt,
              textAlign: TextAlign.center,
              style: context.type.title.copyWith(fontSize: 25),
            ),
          ),
        ),
        const SizedBox(height: 22),
        for (final (i, text) in question.options.indexed)
          Reveal(
            order: i + 3,
            from: const Offset(0, 34),
            child: Padding(
              key: i == question.answer ? rightKey : null,
              padding: const EdgeInsets.only(bottom: 10),
              child: QuizOption(
                letter: String.fromCharCode(65 + i),
                text: text,
                look: switch (choice) {
                  null => OptionLook.open,
                  _ when i == question.answer && i == choice =>
                    OptionLook.right,
                  _ when i == question.answer => OptionLook.missed,
                  _ when i == choice => OptionLook.wrong,
                  _ => OptionLook.other,
                },
                onTap: choice == null ? () => onChoose(i) : null,
              ),
            ),
          ),
      ],
    );
  }
}
