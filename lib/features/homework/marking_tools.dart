import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../core/core.dart';
import '../../data/data.dart';
import 'paper_look.dart';
import 'pen_moves.dart';

/// What a teacher is holding.
enum MarkTool {
  tick('Tick stamp', 'Tap to leave a tick'),
  pen('Red pen', 'Draw with your finger. Scroll at the edge.');

  const MarkTool(this.label, this.hint);

  final String label;
  final String hint;
}

/// The tick stamp and the red pen, standing in a tray, with a way to take the
/// last mark back. The one in hand stands taller.
class ToolTray extends StatelessWidget {
  const ToolTray({
    super.key,
    required this.tool,
    required this.onTool,
    required this.onUndo,
    required this.onClear,
  });

  final MarkTool tool;
  final ValueChanged<MarkTool> onTool;

  /// Null when there is nothing to take back, or nothing to rub out.
  final VoidCallback? onUndo;
  final VoidCallback? onClear;

  @override
  Widget build(BuildContext context) {
    final hint = Swap(
      value: tool,
      child: Text(tool.hint, style: context.type.caption),
    );
    final wide = !context.largeText;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            for (final t in MarkTool.values)
              _Tool(t, held: t == tool, onTap: () => onTool(t)),
            const SizedBox(width: 10),
            Expanded(
              child: wide
                  ? Padding(
                      padding: const EdgeInsets.only(bottom: 7),
                      child: hint,
                    )
                  : const SizedBox.shrink(),
            ),
            RoundButton(
              icon: Symbols.undo_rounded,
              label: 'Undo',
              onTap: onUndo,
            ),
            RoundButton(
              icon: Symbols.ink_eraser_rounded,
              label: 'Rub everything out',
              onTap: onClear,
            ),
          ],
        ),
        if (!wide) Padding(padding: const EdgeInsets.only(top: 6), child: hint),
      ],
    );
  }
}

class _Tool extends StatelessWidget {
  const _Tool(this.tool, {required this.held, required this.onTap});

  final MarkTool tool;
  final bool held;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    final look = PaperLook.of(context);
    return Pressable(
      onTap: onTap,
      label: tool.label,
      selected: held,
      dip: .95,
      radius: Corners.control,
      child: TweenAnimationBuilder<double>(
        tween: Tween(end: held ? 1 : 0),
        duration: context.motion(Motion.slow),
        curve: Motion.pop,
        builder: (context, up, _) => ClipRect(
          child: CustomPaint(
            size: const Size(50, 60),
            painter: _ToolPainter(
              tool,
              up: up,
              pen: (ink: p.pen, cone: look.back, tip: p.ink),
              face: look.face,
              handle: p.isDark ? look.back : p.hill,
              pocket: p.tint(p.accent, .14),
            ),
          ),
        ),
      ),
    );
  }
}

class _ToolPainter extends CustomPainter {
  const _ToolPainter(
    this.tool, {
    required this.up,
    required this.pen,
    required this.face,
    required this.handle,
    required this.pocket,
  });

  final MarkTool tool;

  /// How far it stands out of the tray: 0 at rest, 1 in hand.
  final double up;
  final PenLook pen;
  final Color face;
  final Color handle;

  /// The front of the tray, which hides the foot of each tool.
  final Color pocket;

  @override
  void paint(Canvas canvas, Size size) {
    final x = size.width / 2;
    final top = 13 - 9 * up;
    final shown = (.72 + .28 * up).clamp(0.0, 1.0);
    switch (tool) {
      case MarkTool.pen:
        paintPen(
          canvas,
          Offset(x, top),
          pen,
          size: 1.02,
          angle: math.pi,
          opacity: shown,
        );
      case MarkTool.tick:
        _stamp(canvas, Offset(x, top + 16), shown);
    }
    const corner = Radius.circular(7);
    final first = tool == MarkTool.values.first;
    canvas.drawRRect(
      RRect.fromRectAndCorners(
        Rect.fromLTRB(0, size.height - 15, size.width, size.height),
        topLeft: first ? corner : Radius.zero,
        bottomLeft: first ? corner : Radius.zero,
        topRight: first ? Radius.zero : corner,
        bottomRight: first ? Radius.zero : corner,
      ),
      Paint()..color = pocket,
    );
  }

  /// A round rubber stamp, held so that its face shows.
  void _stamp(Canvas canvas, Offset center, double shown) {
    Paint fill(Color c) => Paint()..color = c.withValues(alpha: shown);
    canvas
      ..drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(center.dx - 6.5, center.dy, 13, 60),
          const Radius.circular(5),
        ),
        fill(handle),
      )
      ..drawCircle(center, 16, fill(pen.ink))
      ..drawCircle(center, 12.6, fill(face))
      ..drawPath(
        Path()
          ..moveTo(center.dx - 6, center.dy + .5)
          ..lineTo(center.dx - 1.6, center.dy + 5.2)
          ..lineTo(center.dx + 6.4, center.dy - 5.4),
        fill(pen.ink)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3.2
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round,
      );
  }

  @override
  bool shouldRepaint(_ToolPainter old) =>
      old.up != up || old.pen != pen || old.pocket != pocket;
}

/// Things teachers write again and again, a tap each. A second tap takes the
/// words back out.
class QuickComments extends StatelessWidget {
  const QuickComments({
    super.key,
    required this.subjectId,
    required this.comment,
  });

  final String subjectId;
  final TextEditingController comment;

  static const _numbers = {'math', 'science', 'computing', 'geography'};

  List<String> get _phrases => [
    'Clear explanation',
    if (_numbers.contains(subjectId)) ...[
      'Show your working',
      'Check your units',
    ] else ...[
      'Lovely detail',
      'Check your spelling',
    ],
    'Good effort',
    'Say why',
    'Read the question again',
  ];

  void _toggle(BuildContext context, String phrase) {
    Haptic.tick(context);
    final words = comment.text.trim();
    final sentence = '$phrase.';
    final String next;
    if (words.contains(sentence)) {
      next = words.replaceFirst(sentence, '').replaceAll('  ', ' ').trim();
    } else {
      final open = words.isNotEmpty && !RegExp(r'[.!?]$').hasMatch(words);
      next = [
        if (words.isNotEmpty) open ? '$words.' : words,
        sentence,
      ].join(' ');
    }
    comment.value = TextEditingValue(
      text: next,
      selection: TextSelection.collapsed(offset: next.length),
    );
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: comment,
    builder: (context, _) => Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final phrase in _phrases)
          ChoicePill(
            phrase,
            selected: comment.text.contains('$phrase.'),
            onTap: () => _toggle(context, phrase),
          ),
      ],
    ),
  );
}

/// A pen stroke that has just been put down, drawing itself.
class FreshStroke extends StatelessWidget {
  const FreshStroke(
    this.stroke, {
    super.key,
    required this.width,
    required this.onDone,
  });

  final PenStroke stroke;
  final double width;
  final VoidCallback onDone;

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: context.motion(const Duration(milliseconds: 240)),
      curve: Curves.easeOut,
      onEnd: onDone,
      builder: (context, t, _) => CustomPaint(
        size: Size.infinite,
        painter: PenPainter(
          [stroke],
          color: context.colors.pen,
          width: width,
          progress: t,
        ),
      ),
    ),
  );
}
