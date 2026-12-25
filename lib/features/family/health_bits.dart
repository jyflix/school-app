import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/core.dart';
import '../../data/data.dart';
import 'visit_sheet.dart';

/// How each outcome looks.
extension CareLook on CareOutcome {
  IconData get icon => switch (this) {
    CareOutcome.backToClass => Symbols.school_rounded,
    CareOutcome.resting => Symbols.bed_rounded,
    CareOutcome.sentHome => Symbols.home_rounded,
  };

  Tone get tone => switch (this) {
    CareOutcome.backToClass => Tone.good,
    CareOutcome.resting => Tone.accent,
    CareOutcome.sentHome => Tone.warn,
  };
}

/// What became of a visit. A rest that nobody noted the end of is over once the
/// student has left, or the day has.
class OutcomeTag extends StatelessWidget implements Roomy {
  const OutcomeTag(this.visit, {super.key});

  final HealthVisit visit;

  @override
  Widget build(BuildContext context) {
    final outcome = visit.outcome;
    final over =
        outcome == CareOutcome.resting &&
        !context.watch<TransportStore>().restsNow(visit);
    return Tag(
      over ? 'Rested' : outcome.label,
      icon: outcome.icon,
      tone: over ? Tone.plain : outcome.tone,
    );
  }
}

/// A drop with a blood group in it.
class BloodDrop extends StatelessWidget {
  const BloodDrop(this.group, {super.key});

  final String group;

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    return Semantics(
      label: 'Blood group $group',
      excludeSemantics: true,
      child: SizedBox(
        width: 58,
        height: 72,
        child: CustomPaint(
          painter: _DropPainter(
            p.isDark ? const Color(0xFFB23A3A) : const Color(0xFFC73E3A),
          ),
          child: Padding(
            padding: const EdgeInsets.only(top: 24, left: 6, right: 6),
            child: Center(
              child: FittedBox(
                child: Text(
                  group,
                  textScaler: TextScaler.noScaling,
                  style: context.type.number.copyWith(
                    color: Colors.white,
                    fontSize: 21,
                    height: 1,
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

class _DropPainter extends CustomPainter {
  const _DropPainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size s) {
    final w = s.width, h = s.height, r = w / 2;
    canvas.drawPath(
      Path()
        ..moveTo(w / 2, 0)
        ..cubicTo(w * .56, h * .2, w, h * .42, w, h - r)
        ..arcToPoint(Offset(0, h - r), radius: Radius.circular(r))
        ..cubicTo(0, h * .42, w * .44, h * .2, w / 2, 0)
        ..close(),
      Paint()..color = color,
    );
  }

  @override
  bool shouldRepaint(_DropPainter old) => old.color != color;
}

/// Visits down a line, newest first, like entries in a diary.
class VisitDiary extends StatelessWidget {
  const VisitDiary(this.visits, {super.key, this.onTap = false});

  final List<HealthVisit> visits;

  /// Whether a visit opens, to change its outcome.
  final bool onTap;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      for (final (i, v) in visits.indexed)
        _Entry(
          v,
          last: i == visits.length - 1,
          onTap: onTap ? () => showVisit(context, v) : null,
        ),
    ],
  );
}

class _Entry extends StatelessWidget {
  const _Entry(this.visit, {required this.last, required this.onTap});

  final HealthVisit visit;
  final bool last;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    final type = context.type;
    final fmt = context.fmt;
    final now = context.watch<TransportStore>().restsNow(visit);
    final entry = IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            width: 26,
            child: Stack(
              alignment: Alignment.topCenter,
              children: [
                if (!last)
                  Positioned(
                    top: 18,
                    bottom: 0,
                    child: Container(width: 2, color: p.line),
                  ),
                Positioned(
                  top: 5,
                  child: Container(
                    width: 14,
                    height: 14,
                    decoration: BoxDecoration(
                      color: now ? p.sun : p.canvas,
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: now ? p.sun : p.inkFaint,
                        width: 3,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(bottom: last ? 4 : 26),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(fmt.dayTime(visit.at), style: type.small),
                  const SizedBox(height: 2),
                  Text(visit.complaint, style: type.row),
                  Text(visit.care, style: type.small.copyWith(color: p.ink)),
                  const SizedBox(height: 8),
                  OutcomeTag(visit),
                ],
              ),
            ),
          ),
        ],
      ),
    );
    if (onTap == null) return MergeSemantics(child: entry);
    return Pressable(onTap: onTap, dip: .985, child: entry);
  }
}
