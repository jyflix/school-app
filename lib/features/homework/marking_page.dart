import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/core.dart';
import '../../data/data.dart';
import 'marking_desk.dart';
import 'marking_done.dart';
import 'marking_sheet.dart';
import 'marking_tools.dart';
import 'marks_so_far.dart';
import 'page_turn.dart';
import 'paper_pile.dart';
import 'score_ruler.dart';
import 'sheet.dart';

/// Marks one homework a page at a time: draw on it, give it a score, write a
/// comment, and send it back.
class MarkingPage extends StatefulWidget {
  const MarkingPage(this.homeworkId, {super.key, this.first}) : change = null;

  /// Changes the marks on one page that has already gone back.
  const MarkingPage.change(this.homeworkId, String studentId, {super.key})
    : first = null,
      change = studentId;

  final String homeworkId;

  /// Whose page goes on top. The others follow in the order they came in.
  final String? first;

  /// Whose marks are being changed, if that is what this is.
  final String? change;

  @override
  State<MarkingPage> createState() => _MarkingPageState();
}

/// A marked page on its way to the pile.
typedef _Turned = ({
  ui.Image page,
  Rect from,
  Rect to,
  double angle,
  Rect window,

  /// How far down the page it was when it was sent.
  double scrolled,
});

class _MarkingPageState extends State<MarkingPage>
    with TickerProviderStateMixin {
  late String _homeworkId;
  late List<String> _queue;

  /// The page being marked, and how many have reached the pile.
  int _at = 0;
  int _landed = 0;

  final _marks = MarksSoFar();
  final _commentFocus = FocusNode();

  MarkTool _tool = MarkTool.tick;
  bool _noScore = false;
  int _refused = 0;

  final _scroll = ScrollController();
  final _window = GlobalKey();
  final _sheet = GlobalKey();
  final _ruler = GlobalKey();
  final _pile = GlobalKey();

  /// Set for the one frame between sending a page back and its lifting off.
  bool _leaving = false;

  _Turned? _turned;
  late final AnimationController _turn;
  late final CurvedAnimation _rise;

  /// Runs for as long as another tap can be the second half of a double tap on
  /// Return, and not meant for what has come up since.
  late final AnimationController _sent;

  @override
  void initState() {
    super.initState();
    _marks.addListener(() => setState(() {}));
    _turn =
        AnimationController(vsync: this, duration: PageTurn.duration, value: 1)
          ..addListener(_onTurn)
          ..addStatusListener((s) {
            if (s.isCompleted) _putDown();
          });
    _rise = CurvedAnimation(
      parent: _turn,
      curve: const Interval(.16, .74, curve: Motion.move),
    );
    _sent = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 400),
      animationBehavior: AnimationBehavior.preserve,
    );
    if (widget.change case final student?) {
      _homeworkId = widget.homeworkId;
      _queue = [student];
      _marks.load(
        context.read<HomeworkStore>().submission(_homeworkId, student)!,
      );
    } else {
      _begin(widget.homeworkId, first: widget.first);
    }
  }

  @override
  void dispose() {
    _rise.dispose();
    _turn.dispose();
    _sent.dispose();
    _turned?.page.dispose();
    _marks.dispose();
    _commentFocus.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _begin(String homeworkId, {String? first}) {
    // The stack stays as it was when the teacher sat down. Work that comes in
    // meanwhile waits for the next round.
    final waiting = [
      for (final s in context.read<HomeworkStore>().submissionsFor(homeworkId))
        if (s.state == SubmissionState.submitted) s.studentId,
    ];
    _homeworkId = homeworkId;
    _queue = [
      if (waiting.contains(first)) first!,
      for (final id in waiting)
        if (id != first) id,
    ];
    _at = 0;
    _landed = 0;
  }

  bool get _finished => _at >= _queue.length;

  void _give(double score, {required bool show}) {
    _noScore = false;
    _marks.give(score);
    // The score is written at the foot of the page, which may be out of sight.
    if (show) _bringIntoView(_sheet, atEnd: true);
  }

  void _bringIntoView(GlobalKey key, {bool atEnd = false}) {
    final box = key.currentContext;
    if (box == null) return;
    Scrollable.ensureVisible(
      box,
      duration: context.motion(Motion.slow),
      curve: Motion.enter,
      alignment: .5,
      alignmentPolicy: atEnd
          ? ScrollPositionAlignmentPolicy.keepVisibleAtEnd
          : ScrollPositionAlignmentPolicy.explicit,
    );
  }

  void _return(Homework homework, String studentId) {
    if (_leaving) return;
    final score = _marks.score;
    if (score == null && (_sent.isAnimating || _turned != null)) return;
    // Someone who has marked the next page already need not wait for the last
    // one to land.
    if (_turned != null) _turn.value = 1;
    if (score == null) {
      Haptic.warn(context);
      setState(() {
        _noScore = true;
        _refused++;
      });
      return _bringIntoView(_ruler);
    }
    _commentFocus.unfocus();
    if (widget.change != null) return _sendChange(homework, studentId, score);
    if (context.calm) return _send(homework, studentId, score, null);
    // One frame from now the caret and the hint have gone, and the page can be
    // copied as it would look on paper.
    setState(() => _leaving = true);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _send(homework, studentId, score, _lift());
    });
  }

  /// One page put right goes straight back, and so does the teacher.
  void _sendChange(Homework homework, String studentId, double score) {
    if (!_marks.isEmpty) {
      context.read<HomeworkStore>().returnWork(
        homework.id,
        studentId,
        score: score,
        comment: _marks.comment.text.trim(),
        strokes: _marks.strokes,
      );
      Haptic.success(context);
      final name = context.read<DirectoryStore>().student(studentId).firstName;
      Toast.show(context, '$name can see the new marks');
    }
    Navigator.pop(context);
  }

  void _send(
    Homework homework,
    String studentId,
    double score,
    _Turned? turned,
  ) {
    context.read<HomeworkStore>().returnWork(
      homework.id,
      studentId,
      score: score,
      comment: _marks.comment.text.trim(),
      strokes: _marks.strokes,
    );
    _marks.clear();
    _sent.forward(from: 0);
    setState(() {
      _leaving = false;
      _at++;
      _turned = turned;
      if (turned == null) _landed = _at;
    });
    if (_scroll.hasClients) _scroll.jumpTo(0);
    if (turned == null) return Haptic.success(context);
    _turn.value = 0;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      // After the last page the pile is somewhere else, so look again.
      final pile = rectOf(_pile);
      if (pile != null) {
        final (:rect, :angle) = topOfPile(pile, _at);
        setState(
          () => _turned = (
            page: turned.page,
            from: turned.from,
            to: rect,
            angle: angle,
            window: turned.window,
            scrolled: turned.scrolled,
          ),
        );
      }
      _turn.forward(from: 0);
    });
  }

  /// Takes a picture of the page as it lies there.
  _Turned? _lift() {
    final page = _sheet.currentContext?.findRenderObject();
    final from = rectOf(_sheet);
    final window = rectOf(_window);
    if (page is! RenderRepaintBoundary || from == null || window == null) {
      return null;
    }
    return (
      page: page.toImageSync(
        pixelRatio: math.min(
          MediaQuery.devicePixelRatioOf(context),
          4000 / from.longestSide,
        ),
      ),
      from: from,
      to: from,
      angle: 0,
      window: window,
      scrolled: _scroll.offset,
    );
  }

  void _onTurn() {
    if (_landed == _at || _turn.value < PageTurn.landsAt) return;
    Haptic.success(context);
    setState(() => _landed = _at);
  }

  void _putDown() {
    final page = _turned?.page;
    setState(() => _turned = null);
    page?.dispose();
  }

  Future<void> _askToLeave(String name) async {
    final change = widget.change != null;
    final go = await confirm(
      context,
      title: change ? 'Keep the old marks?' : 'Leave this page unmarked?',
      message: change
          ? "What you changed on $name's page will be lost."
          : "What you put on $name's page will be lost.",
      action: 'Leave',
      cancel: 'Keep marking',
      danger: true,
    );
    if (go && mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    final media = MediaQuery.of(context);
    final store = context.watch<HomeworkStore>();
    final directory = context.watch<DirectoryStore>();
    final homework = store.byId(_homeworkId);
    final typing = media.viewInsets.bottom > 0;
    // A short screen has no room for a desk that stays put.
    final tall = media.size.height >= 700 && !context.largeText;
    final student = _queue.isEmpty
        ? null
        : directory.student(_queue[math.min(_at, _queue.length - 1)]);
    final work = _finished ? null : store.submission(homework.id, _queue[_at]);
    final picker = Shake(
      key: _ruler,
      trigger: _refused,
      child: ScorePicker(
        value: _marks.score,
        max: homework.points,
        onChanged: (v) => _give(v, show: tall),
      ),
    );
    final side = PageFrame.margin(context);

    return PopScope(
      canPop: _marks.isEmpty,
      onPopInvokedWithResult: (popped, _) {
        if (!popped) _askToLeave(student!.firstName);
      },
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: overlayFor(p.brightness),
        child: Scaffold(
          backgroundColor: p.canvas,
          body: Stack(
            children: [
              Column(
                children: [
                  MarkingBar(
                    homework: homework,
                    title: widget.change == null ? null : 'Change the marks',
                    at: _at,
                    of: _queue.length,
                    pile: widget.change != null
                        ? null
                        : _finished
                        ? null
                        : LandingPile(_landed, key: _pile, size: 46),
                  ),
                  Expanded(
                    key: _window,
                    child: work == null
                        ? AnimatedBuilder(
                            animation: _sent,
                            builder: (context, child) => IgnorePointer(
                              ignoring: _sent.isAnimating,
                              child: child,
                            ),
                            child: MarkingDone(
                              homework: homework,
                              marked: _queue.length,
                              landed: _landed,
                              pile: _pile,
                              onNext: (id) => setState(() => _begin(id)),
                            ),
                          )
                        : SingleChildScrollView(
                            controller: _scroll,
                            keyboardDismissBehavior:
                                ScrollViewKeyboardDismissBehavior.onDrag,
                            padding: EdgeInsets.fromLTRB(side, 10, side, 24),
                            child: _paper(
                              homework,
                              student!,
                              work,
                              typing: typing,
                              score: [
                                if (!tall) ...[
                                  const SizedBox(height: 10),
                                  picker,
                                ],
                              ],
                            ),
                          ),
                  ),
                  if (student != null)
                    Unfold(
                      open: !_finished && !typing,
                      child: MarkingDesk(
                        score: tall ? picker : null,
                        problem: _noScore
                            ? 'Slide the pen along the ruler to give a score.'
                            : null,
                        tools: ToolTray(
                          tool: _tool,
                          onTool: (t) => setState(() => _tool = t),
                          onUndo: _marks.canUndo ? _marks.undo : null,
                          onClear: _marks.strokes.isEmpty
                              ? null
                              : () => _marks.draw(const []),
                        ),
                        action: AppButton(
                          'Return to ${student.firstName}',
                          wide: true,
                          onPressed: _finished
                              ? null
                              : () => _return(homework, student.id),
                        ),
                      ),
                    ),
                ],
              ),
              if (_turned case final turned?)
                Positioned.fill(
                  child: PageTurn(
                    animation: _turn,
                    page: turned.page,
                    from: turned.from,
                    to: turned.to,
                    angle: turned.angle,
                    window: turned.window,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _paper(
    Homework homework,
    Student student,
    Submission work, {
    required bool typing,
    required List<Widget> score,
  }) => AnimatedBuilder(
    animation: _rise,
    // The next page starts where the last one was, then slides into place.
    builder: (context, child) => Transform.translate(
      offset: Offset(0, -(_turned?.scrolled ?? 0) * (1 - _rise.value)),
      child: child,
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SheetWidth(
          child: RisingPage(
            index: _at,
            waiting: _queue.length - _at - 1,
            rise: _rise,
            child: RepaintBoundary(
              key: _sheet,
              child: MarkingSheet(
                key: ValueKey(work.id),
                work: work,
                name: student.name,
                points: homework.points,
                strokes: _marks.strokes,
                onStrokes: _marks.draw,
                tool: typing ? null : _tool,
                score: _marks.score,
                refused: _refused,
                comment: _marks.comment,
                commentFocus: _commentFocus,
                hints: !_leaving,
              ),
            ),
          ),
        ),
        ...score,
        const SizedBox(height: 26),
        QuickComments(subjectId: homework.subjectId, comment: _marks.comment),
        WordsLarge(work.text),
      ],
    ),
  );
}
