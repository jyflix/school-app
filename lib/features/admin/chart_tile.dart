import 'dart:ui' show lerpDouble;

import 'package:material_ui/material_ui.dart';

import '../../app/subject_tile.dart';
import '../../core/core.dart';
import 'chart_plan.dart';
import 'lesson_look.dart';

/// One lesson on the wall chart.
///
/// [open] runs from 0, a tile in the week, to 1, the small mark beside that
/// lesson in the day's list. In between it is on its way from one to the other.
class ChartTile extends StatelessWidget {
  const ChartTile(
    this.lesson, {
    super.key,
    required this.size,
    this.byClass = false,
    this.now = false,
    this.open = 0,
  });

  final ChartLesson lesson;
  final Size size;

  /// Shows the class and room, for a teacher's week.
  final bool byClass;

  /// The lesson going on right now. It wears the sun.
  final bool now;
  final double open;

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    final type = context.type;
    final id = lesson.lesson.subjectId;
    final tile = tileLook(id);
    final mark = SubjectLook.of(id);
    final fill = Color.lerp(tile.fill, mark.color, open)!;
    final words = (1 - open * 2.4).clamp(0.0, 1.0);
    final glyph = byClass ? (open * 2 - 1).clamp(0.0, 1.0) : 1.0;

    Text line(String text, TextStyle style) => Text(
      text,
      maxLines: 1,
      softWrap: false,
      style: style.copyWith(color: tile.ink, height: 1.15),
    );

    final face = Stack(
      children: [
        if (glyph > 0)
          Align(
            alignment: Alignment(0, byClass ? 0 : lerpDouble(-.5, 0, open)!),
            child: Opacity(
              opacity: glyph,
              child: Icon(
                mark.icon,
                size: lerpDouble(19, 20.2, open),
                color: tile.ink,
                fill: 1,
              ),
            ),
          ),
        if (words > 0)
          Positioned.fill(
            child: Opacity(
              opacity: words,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 3),
                child: Align(
                  alignment: Alignment(0, byClass ? 0 : .66),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: byClass
                        ? Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              line(
                                lesson.lesson.classId,
                                type.number.copyWith(fontSize: 17),
                              ),
                              line(
                                lesson.lesson.room,
                                type.caption.copyWith(fontSize: 11.5),
                              ),
                            ],
                          )
                        : line(
                            shortSubject(id),
                            type.caption.copyWith(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                  ),
                ),
              ),
            ),
          ),
        if (lesson.day.cover != null && words > 0)
          PositionedDirectional(
            top: 3,
            end: 3,
            child: Icon(
              lesson.day.needsCover
                  ? Symbols.person_off_rounded
                  : Symbols.swap_horiz_rounded,
              size: 13,
              color: tile.ink.withValues(alpha: words),
              fill: 1,
              weight: 700,
            ),
          ),
      ],
    );

    final body = SizedBox.fromSize(
      size: size,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: fill,
          borderRadius: BorderRadius.circular(11.5),
          border: now && open < 1
              ? Border.all(
                  color: p.sun.withValues(alpha: 1 - open),
                  width: 2.5,
                  strokeAlign: BorderSide.strokeAlignOutside,
                )
              : null,
        ),
        child: face,
      ),
    );
    if (!now || open >= 1) return body;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        body,
        PositionedDirectional(
          top: -6,
          end: -6,
          child: Opacity(opacity: 1 - open, child: const _Sun()),
        ),
      ],
    );
  }
}

/// The small sun on the lesson that is going on.
class _Sun extends StatelessWidget {
  const _Sun();

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: context.colors.canvas,
      shape: BoxShape.circle,
    ),
    child: const Padding(
      padding: EdgeInsets.all(2.5),
      child: LiveDot(size: 11),
    ),
  );
}
