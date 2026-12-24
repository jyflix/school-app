import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/core.dart';
import '../../data/data.dart';
import 'bits.dart';
import 'marking_done.dart';
import 'marking_sheet.dart';
import 'marking_tools.dart';
import 'page_turn.dart';
import 'paper_pile.dart';
import 'score_ruler.dart';
import 'sheet.dart';

/// Marks one homework a page at a time: draw on it, give it a score, write a
/// comment, and send it back.
class MarkingPage extends StatefulWidget {
  const MarkingPage(this.homeworkId, {super.key, this.first});

  final String homeworkId;

  /// Whose page goes on top. The others follow in the order they came in.
  final String? first;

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
    with SingleTickerProviderStateMixin {
  late String _homeworkId;
  late List<String> _queue;

  /// The page being marked, and how many have reached the pile.
  int _at = 0;
  int _landed = 0;

  // What has been put on this page so far.
  List<PenStroke> _strokes = const [];
  final _before = <List<PenStroke>>[];
  double? _score;
  final _comment = TextEditingController();
  final _commentFocus = FocusNode();

  MarkTool _tool = MarkTool.tick;
  bool _noScore = false;
  int _refused = 0;

  final _scroll = ScrollController();
  final _window = GlobalKey();
  final _sheet = GlobalKey();
  final _pile = GlobalKey();

  _Turned? _turned;
  late final AnimationController _turn;
  late final CurvedAnimation _rise;

  @override
  void initState() {
    super.initState();
    _comment.addListener(() => setState(() {}));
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
    _begin(widget.homeworkId, first: widget.first);
  }

  @override
  void dispose() {
    _rise.dispose();
    _turn.dispose();
    _turned?.page.dispose();
    _comment.dispose();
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

  bool get _dirty =>
      _strokes.isNotEmpty || _score != null || _comment.text.trim().isNotEmpty;

  void _draw(List<PenStroke> strokes) => setState(() {
    _before.add(_strokes);
    _strokes = strokes;
  });

  void _give(double score, {required bool show}) {
    setState(() {
      _score = score;
      _noScore = false;
    });
    // The score is written at the foot of the page, which may be out of sight.
    final box = _sheet.currentContext;
    if (!show || box == null) return;
    Scrollable.ensureVisible(
      box,
      duration: context.motion(Motion.slow),
      curve: Motion.enter,
      alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtEnd,
    );
  }

  void _return(Homework homework, String studentId) {
    if (_turned != null) return;
    final score = _score;
    if (score == null) {
      Haptic.warn(context);
      return setState(() {
        _noScore = true;
        _refused++;
      });
    }
    _commentFocus.unfocus();
    final turned = context.calm ? null : _lift();
    context.read<HomeworkStore>().returnWork(
      homework.id,
      studentId,
      score: score,
      comment: _comment.text.trim(),
      strokes: _strokes,
    );
    _comment.clear();
    setState(() {
      _strokes = const [];
      _before.clear();
      _score = null;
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
    final go = await confirm(
      context,
      title: 'Leave this page unmarked?',
      message: 'What you put on $name’s page will be lost.',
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
    final work = _finished
        ? null
        : store.submission(homework.id, _queue[_at]);
    final picker = ScorePicker(
      value: _score,
      max: homework.points,
      onChanged: (v) => _give(v, show: tall),
    );
    final side = PageFrame.margin(context);

    return PopScope(
      canPop: !_dirty,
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
                    at: _at,
                    of: _queue.length,
                    pile: _finished
                        ? null
                        : LandingPile(_landed, key: _pile, size: 46),
                  ),
                  Expanded(
                    key: _window,
                    child: work == null
                        ? MarkingDone(
                            homework: homework,
                            marked: _queue.length,
                            landed: _landed,
                            pile: _pile,
                            onNext: (id) => setState(() => _begin(id)),
                          )
                        : SingleChildScrollView(
                            controller: _scroll,
                            padding: EdgeInsets.fromLTRB(side, 10, side, 24),
                            child: _paper(homework, student!, work, [
                              if (!tall) ...[
                                const SizedBox(height: 10),
                                picker,
                              ],
                            ]),
                          ),
                  ),
                  if (student != null)
                    Unfold(
                      open: !_finished && !typing,
                      child: _Desk(
                        score: tall ? picker : null,
                        problem: _noScore
                            ? 'Slide the pen along the ruler to give a score.'
                            : null,
                        refused: _refused,
                        tools: ToolTray(
                          tool: _tool,
                          onTool: (t) => setState(() => _tool = t),
                          onUndo: _before.isEmpty
                              ? null
                              : () => setState(
                                  () => _strokes = _before.removeLast(),
                                ),
                          onClear: _strokes.isEmpty
                              ? null
                              : () => _draw(const []),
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
    Submission work,
    List<Widget> score,
  ) => AnimatedBuilder(
    animation: _rise,
    // The next page starts where the last one was, then slides into place.
    builder: (context, child) => Transform.translate(
      offset: Offset(0, -(_turned?.scrolled ?? 0) * (1 - _rise.value)),
      child: child,
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        RisingPage(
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
              strokes: _strokes,
              onStrokes: _draw,
              tool: _tool,
              score: _score,
              refused: _refused,
              comment: _comment,
              commentFocus: _commentFocus,
            ),
          ),
        ),
        ...score,
        const SizedBox(height: 26),
        QuickComments(subjectId: homework.subjectId, comment: _comment),
        WordsLarge(work.text),
      ],
    ),
  );
}

/// The bar along the top: how far through the stack, and the finished pile.
class MarkingBar extends StatelessWidget {
  const MarkingBar({
    super.key,
    required this.homework,
    required this.at,
    required this.of,
    required this.pile,
  });

  final Homework homework;
  final int at;
  final int of;
  final Widget? pile;

  @override
  Widget build(BuildContext context) {
    final type = context.type;
    final side = PageFrame.margin(context);
    final count = of == 0 ? 'Marking' : '${math.min(at + 1, of)} of $of';
    return Padding(
      padding: EdgeInsetsDirectional.fromSTEB(
        math.max(6, side - 14),
        MediaQuery.paddingOf(context).top,
        side,
        6,
      ),
      child: Column(
        children: [
          ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 56),
            child: Row(
              children: [
                RoundButton(
                  icon: Symbols.close_rounded,
                  label: 'Close',
                  onTap: () => Navigator.maybePop(context),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Swap(
                        value: count,
                        child: Text(count, style: type.number),
                      ),
                      Text(
                        '${homework.classId}, ${homework.title}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: type.caption,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                SizedBox.square(dimension: 46, child: pile),
              ],
            ),
          ),
          if (of > 0)
            Padding(
              padding: EdgeInsetsDirectional.only(
                start: side - math.max(6, side - 14),
                top: 4,
              ),
              child: ProgressLine(at / of, height: 5, label: 'Marked'),
            ),
        ],
      ),
    );
  }
}

/// The part of the desk nearest the teacher: tools, ruler and the way out.
class _Desk extends StatelessWidget {
  const _Desk({
    required this.tools,
    required this.score,
    required this.problem,
    required this.refused,
    required this.action,
  });

  final Widget tools;

  /// Null when there is only room for it with the page.
  final Widget? score;
  final String? problem;
  final int refused;
  final Widget action;

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    final side = PageFrame.margin(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: p.canvas,
        border: Border(top: BorderSide(color: p.line)),
      ),
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          side,
          8,
          side,
          12 + MediaQuery.paddingOf(context).bottom,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            tools,
            if (score case final score?) ...[
              const SizedBox(height: 6),
              Shake(trigger: refused, child: score),
            ],
            Resize(
              child: problem == null
                  ? const SizedBox(width: double.infinity, height: 8)
                  : Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      child: ProblemLine(problem!),
                    ),
            ),
            action,
          ],
        ),
      ),
    );
  }
}
