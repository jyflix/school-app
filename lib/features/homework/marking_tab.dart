import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../app/nav.dart';
import '../../core/core.dart';
import '../../data/data.dart';
import 'bits.dart';
import 'paper_look.dart';
import 'paper_pile.dart';
import 'pen_moves.dart';
import 'sheet.dart';
import 'sheet_layout.dart';

/// Everything waiting for a teacher's red pen: the stack itself, and the same
/// pages by homework.
class MarkingTab extends StatelessWidget {
  const MarkingTab({super.key});

  @override
  Widget build(BuildContext context) {
    final store = context.watch<HomeworkStore>();
    final me = context.watch<SessionStore>().me;
    final waiting = store.toMark(me.id);
    if (waiting.isEmpty) {
      return PageFrame(
        title: Feature.marking.title,
        children: [
          EmptyState(
            title: 'All marked',
            message:
                'Nobody is waiting for you. New work lands here as it is '
                'handed in.',
            action: 'See what you have set',
            onAction: () => context.open(Feature.homework),
          ),
        ],
      );
    }
    final piles = <String, int>{};
    for (final s in waiting) {
      piles[s.homeworkId] = (piles[s.homeworkId] ?? 0) + 1;
    }
    final top = waiting.first;
    void start() => context.open(
      Feature.marking,
      arg: '${top.homeworkId}/${top.studentId}',
    );
    return PageFrame(
      title: Feature.marking.title,
      children: [
        _Count(waiting.length),
        _Stack(
          top: top,
          homework: store.byId(top.homeworkId),
          count: waiting.length,
          onTap: start,
        ),
        Padding(
          padding: const EdgeInsets.only(top: 16),
          child: AppButton(
            'Start marking',
            wide: true,
            icon: Symbols.stylus_note_rounded,
            onPressed: start,
          ),
        ),
        Section(
          title: 'By homework',
          child: Rows(
            indent: 58,
            children: [
              for (final MapEntry(key: id, value: count) in piles.entries)
                RowTile(
                  leading: ClassPlate(store.byId(id).classId),
                  title: store.byId(id).title,
                  subtitle: '${Fmt.count(count, 'page')} waiting',
                  // The words need the room more than the picture does.
                  trailing: context.cramped
                      ? null
                      : ExcludeSemantics(child: PaperPile(count, size: 46)),
                  onTap: () => context.open(Feature.marking, arg: id),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _Count extends StatelessWidget {
  const _Count(this.count);

  final int count;

  @override
  Widget build(BuildContext context) {
    final type = context.type;
    return Semantics(
      label: '$count to mark',
      excludeSemantics: true,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        spacing: 9,
        children: [
          CountUp(count, style: type.figure.copyWith(fontSize: 54)),
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Text(
              'to mark',
              style: type.row.copyWith(fontWeight: FontWeight.w500),
            ),
          ),
        ],
      ),
    );
  }
}

/// The stack as it lies on the desk, with the pen on top of it.
class _Stack extends StatelessWidget {
  const _Stack({
    required this.top,
    required this.homework,
    required this.count,
    required this.onTap,
  });

  final Submission top;
  final Homework homework;
  final int count;
  final VoidCallback onTap;

  static const _lines = 5;

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    final look = PaperLook.of(context);
    final name = context.watch<DirectoryStore>().nameOf(top.studentId);
    return Padding(
      padding: const EdgeInsets.only(top: 22),
      child: Pressable(
        onTap: onTap,
        label: 'Start with $name',
        excludeChildSemantics: true,
        dip: .985,
        radius: 6,
        child: Center(
          heightFactor: 1,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: Sheet.maxWidth),
            child: CustomPaint(
              painter: _UnderPainter(math.min(count - 1, 4), look),
              foregroundPainter: _RestingPen((ink: p.pen, cone: look.back)),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(4, 0, 4, 14),
                child: Transform.rotate(
                  angle: -.012,
                  child: Sheet.handedIn(
                    top,
                    homework: homework,
                    name: name,
                    child: LayoutBuilder(
                      builder: (context, box) => SizedBox(
                        height:
                            (SheetLayout.top + SheetLayout.pitch * _lines + 6) *
                            Sheet.unit(box.maxWidth),
                        child: ClipRect(
                          child: OverflowBox(
                            alignment: Alignment.topCenter,
                            maxHeight: double.infinity,
                            child: SheetBuilder(
                              top,
                              builder: (context, layout) => SheetPage(layout),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The corners of the pages underneath.
class _UnderPainter extends CustomPainter {
  const _UnderPainter(this.sheets, this.look);

  final int sheets;
  final PaperLook look;

  static const _lies = [
    (.021, Offset(1, 6)),
    (-.03, Offset(-2, 8)),
    (.036, Offset(3, 9)),
    (-.006, Offset(0, 12)),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final sheet = Rect.fromCenter(
      center: Offset.zero,
      width: size.width - 10,
      height: size.height - 16,
    );
    for (final (angle, shift) in _lies.take(sheets).toList().reversed) {
      final center = size.center(shift - const Offset(0, 5));
      canvas
        ..save()
        ..translate(center.dx, center.dy)
        ..rotate(angle)
        ..drawRect(sheet, Paint()..color = look.face)
        ..drawRect(
          sheet,
          Paint()
            ..color = look.edge
            ..style = PaintingStyle.stroke,
        )
        ..restore();
    }
  }

  @override
  bool shouldRepaint(_UnderPainter old) =>
      old.sheets != sheets || old.look != look;
}

/// A red pen lying across the corner of the stack.
class _RestingPen extends CustomPainter {
  const _RestingPen(this.look);

  final PenLook look;

  @override
  void paint(Canvas canvas, Size size) => paintPen(
    canvas,
    Offset(size.width - 118, size.height - 26),
    look,
    size: 1.12,
    angle: 1.18,
  );

  @override
  bool shouldRepaint(_RestingPen old) => old.look != look;
}
