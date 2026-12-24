import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../core/core.dart';
import '../../data/data.dart';
import 'bits.dart';

/// The bar along the top: how far through the stack, and the finished pile.
class MarkingBar extends StatelessWidget {
  const MarkingBar({
    super.key,
    required this.homework,
    required this.at,
    required this.of,
    required this.pile,
    this.title,
  });

  final Homework homework;

  /// Stands in for how far through the stack, when there is no stack.
  final String? title;
  final int at;
  final int of;
  final Widget? pile;

  @override
  Widget build(BuildContext context) {
    final type = context.type;
    final side = PageFrame.margin(context);
    final count =
        title ?? (of == 0 ? 'Marking' : '${math.min(at + 1, of)} of $of');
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
          if (of > 0 && title == null)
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
class MarkingDesk extends StatelessWidget {
  const MarkingDesk({
    super.key,
    required this.tools,
    required this.score,
    required this.problem,
    required this.action,
  });

  final Widget tools;

  /// Null when there is only room for it with the page.
  final Widget? score;
  final String? problem;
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
            if (score case final score?) ...[const SizedBox(height: 6), score],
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
