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
/// The marks write themselves again: every pen stroke, then the score with a
/// ring round it, then the comment.
class MarkedSheet extends StatefulWidget {
  const MarkedSheet({
    super.key,
    required this.work,
    required this.points,
    required this.name,
    required this.date,
    required this.signature,
    this.play = true,
  });

  final Submission work;
  final int points;

  /// Whose work it is, and when it was handed in.
  final String name;
  final String date;

  /// Who marked it, and when.
  final String signature;

  /// Off shows everything at once.
  final bool play;

  @override
  State<MarkedSheet> createState() => _MarkedSheetState();
}

class _MarkedSheetState extends State<MarkedSheet>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(vsync: this)
    ..addListener(_follow)
    ..addStatusListener((_) => setState(() {}));
  TeacherMarks? _marks;
  PenFollower? _follower;
  bool _started = false;

  @override
  void dispose() {
    _controller.dispose();
    _marks?.dispose();
    super.dispose();
  }

  bool get _plays => widget.play && !context.calm;

  void _start() {
    final page = Scrollable.maybeOf(context);
    _follower = page == null ? null : PenFollower(page);
    _controller
      ..duration = Duration(milliseconds: _marks!.ms.round())
      ..forward(from: 0);
  }

  /// Room for the button below the sheet, and for the edge of the screen.
  static const _below = 84.0;

  void _follow() {
    final marks = _marks;
    if (marks == null || !_controller.isAnimating) return;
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
      points: widget.points,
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
    _marks?.dispose();
    _marks = next;
    if (!_started) {
      _started = true;
      if (_plays) {
        // The length of the replay is only known once it has been laid out.
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _start();
        });
      }
    }
    return next;
  }

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    final look = PaperLook.of(context);
    final work = widget.work;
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
                        RepaintBoundary(
                          child: CustomPaint(
                            foregroundPainter: MarksPainter(
                              marks,
                              animation: _controller,
                              still: !_plays,
                              look: (ink: p.pen, cone: look.back),
                            ),
                            child: Sheet(
                              name: widget.name,
                              date: widget.date,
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
        if (_plays)
          UnderSheet(
            child: _controller.value < 1
                ? AppButton(
                    'Skip to the end',
                    key: const ValueKey('skip'),
                    small: true,
                    kind: ButtonKind.soft,
                    icon: Symbols.skip_next_rounded,
                    onPressed: () => _controller.value = 1,
                  )
                : AppButton(
                    'Play again',
                    key: const ValueKey('again'),
                    small: true,
                    kind: ButtonKind.soft,
                    icon: Symbols.replay_rounded,
                    onPressed: _start,
                  ),
          ),
      ],
    );
  }
}
