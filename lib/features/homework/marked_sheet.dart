import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../core/core.dart';
import '../../data/data.dart';
import 'paper_look.dart';
import 'pen_follower.dart';
import 'photo_print.dart';
import 'sheet.dart';
import 'sheet_layout.dart';
import 'teacher_marks.dart';

/// Marked work: the student's page with everything the teacher wrote on it.
///
/// For someone who has not seen them yet the marks write themselves again:
/// every pen stroke, then the score with a ring round it, then the comment.
class MarkedSheet extends StatefulWidget {
  const MarkedSheet({
    super.key,
    required this.homework,
    required this.work,
    required this.name,
    required this.signature,
    required this.play,
    this.replay = true,
  });

  final Homework homework;
  final Submission work;

  /// Whose work it is.
  final String name;

  /// Who marked it, and when.
  final String signature;

  /// Whether the marks write themselves as this opens. Otherwise they are all
  /// there.
  final bool play;

  /// Whether they can be played again. The teacher who wrote them need not.
  final bool replay;

  @override
  State<MarkedSheet> createState() => _MarkedSheetState();
}

class _MarkedSheetState extends State<MarkedSheet>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller =
      AnimationController(
          vsync: this,
          value: widget.play && !context.calm ? 0 : 1,
        )
        ..addListener(_follow)
        ..addStatusListener((_) => setState(() {}));
  TeacherMarks? _marks;
  PenFollower? _follower;

  @override
  void dispose() {
    _controller.dispose();
    _marks?.dispose();
    super.dispose();
  }

  void _start() {
    final page = Scrollable.maybeOf(context);
    _follower = page == null ? null : PenFollower(page);
    _controller
      ..duration = Duration(milliseconds: _marks!.ms.round())
      ..forward(from: 0);
  }

  /// Its button and the one that plays the marks again take each other's place,
  /// so each lets the second half of a double tap go by.
  void _skip() {
    TapGuard.of(context)?.hold();
    _controller.value = 1;
    _bringIntoView();
  }

  void _playAgain() {
    TapGuard.of(context)?.hold();
    _start();
  }

  void _follow() {
    if (_controller.isAnimating) _bringIntoView();
  }

  /// Room for the button below the sheet, and for the edge of the screen.
  static const _below = 84.0;

  /// Moves the page to what the pen is writing, or to the score at the end.
  void _bringIntoView() {
    final marks = _marks!;
    final area = marks.areaAt(_controller.value);
    final foot = marks.foot;
    _follower?.show(context.findRenderObject()!, [
      // The score and the comment belong together, where there is room.
      if (area.bottom > foot.top)
        Rect.fromLTRB(0, foot.top, foot.right, foot.bottom + _below),
      Rect.fromLTRB(0, area.top - 32, foot.right, area.bottom + 32),
    ]);
  }

  TeacherMarks _layOut(BuildContext context, double width, double pageHeight) {
    final next = TeacherMarks(
      work: widget.work,
      points: widget.homework.points,
      signature: widget.signature,
      width: width,
      foot: SheetLayout.head * Sheet.unit(width) + pageHeight,
      scaler: MediaQuery.textScalerOf(context),
      type: context.type,
    );
    if (_marks?.isLike(next) ?? false) {
      next.dispose();
      return _marks!;
    }
    if (_marks == null && _controller.value == 0) {
      // The length of the replay is only known once it has been laid out.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _start();
      });
    }
    _marks?.dispose();
    return _marks = next;
  }

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    final look = PaperLook.of(context);
    final work = widget.work;
    final playing = _controller.value < 1;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        LayoutBuilder(
          builder: (context, box) {
            final width = math.min(box.maxWidth, Sheet.maxWidth);
            return SheetBuilder(
              work,
              builder: (context, layout) {
                final marks = _layOut(
                  context,
                  width,
                  layout.height * Sheet.unit(width),
                );
                return Center(
                  heightFactor: 1,
                  child: SizedBox(
                    width: width,
                    child: Stack(
                      children: [
                        GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          // The button below says the same out loud.
                          excludeFromSemantics: true,
                          onTap: playing ? _skip : null,
                          child: RepaintBoundary(
                            child: CustomPaint(
                              foregroundPainter: MarksPainter(
                                marks,
                                animation: _controller,
                                still: context.calm,
                                look: (ink: p.pen, cone: look.back),
                              ),
                              child: Sheet.handedIn(
                                work,
                                homework: widget.homework,
                                name: widget.name,
                                foot: Semantics(
                                  label:
                                      'Marked ${marks.spokenScore}. '
                                      '${work.comment} ${widget.signature}',
                                  child: Container(
                                    height: marks.footHeight,
                                    decoration: BoxDecoration(
                                      border: Border(
                                        top: BorderSide(
                                          color: look.margin,
                                          width: 1.2,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                                child: SheetPage(layout, who: widget.name),
                              ),
                            ),
                          ),
                        ),
                        if (work.photo != null)
                          LookCloser(
                            layout,
                            name: widget.name,
                            strokes: work.strokes,
                            head: SheetLayout.head,
                          ),
                      ],
                    ),
                  ),
                );
              },
            );
          },
        ),
        if (widget.replay && !context.calm)
          UnderSheet(
            child: playing
                ? AppButton(
                    'Skip to the end',
                    key: const ValueKey('skip'),
                    small: true,
                    kind: ButtonKind.soft,
                    icon: Symbols.skip_next_rounded,
                    onPressed: _skip,
                  )
                : AppButton(
                    'Play again',
                    key: const ValueKey('again'),
                    small: true,
                    kind: ButtonKind.plain,
                    icon: Symbols.replay_rounded,
                    onPressed: _playAgain,
                  ),
          ),
      ],
    );
  }
}
