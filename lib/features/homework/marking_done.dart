import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/core.dart';
import '../../data/data.dart';
import 'paper_pile.dart';

/// The end of a stack: every page face down, stamped, and what could be next.
class MarkingDone extends StatelessWidget {
  const MarkingDone({
    super.key,
    required this.homework,
    required this.marked,
    required this.landed,
    required this.pile,
    required this.onNext,
  });

  final Homework homework;

  /// Whose pages were marked just now. None when there was nothing to mark.
  final List<String> marked;

  /// How many of them have reached the pile. The last may still be in the air.
  final int landed;

  /// Marks where the last page should land.
  final GlobalKey pile;

  /// Starts on another homework.
  final ValueChanged<String> onNext;

  @override
  Widget build(BuildContext context) {
    final type = context.type;
    final store = context.watch<HomeworkStore>();
    final waiting = store.toMark(context.watch<SessionStore>().me.id);
    final next = waiting.firstOrNull?.homeworkId;
    final left = waiting.where((s) => s.homeworkId == next).length;
    final other = next == null ? null : store.byId(next);
    // With nothing marked just now, the pile is what was marked before.
    final pileUp = marked.isEmpty
        ? store.submissionsFor(homework.id).length
        : landed;
    return LayoutBuilder(
      builder: (context, box) {
        final size = math.min(216.0, box.maxHeight * .46);
        return SingleChildScrollView(
          padding: EdgeInsets.symmetric(horizontal: PageFrame.margin(context)),
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: box.maxHeight),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const SizedBox(height: 12),
                ExcludeSemantics(
                  child: Stack(
                    alignment: Alignment.center,
                    clipBehavior: Clip.none,
                    children: [
                      LandingPile(pileUp, key: pile, size: size),
                      Stamp(
                        'ALL MARKED',
                        color: context.colors.pen,
                        size: size * .125,
                        show: landed == marked.length,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),
                Text(
                  switch (marked) {
                    [] => 'All marked',
                    [_] => 'One page marked',
                    [_, _] => 'Both marked',
                    _ => 'All ${marked.length} marked',
                  },
                  style: type.display,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 8),
                Text(
                  switch (marked) {
                    [] =>
                      'Everything handed in for ${homework.title} has its '
                          'marks.',
                    [final id] =>
                      '${context.read<DirectoryStore>().student(id).firstName} '
                          'can see what you wrote.',
                    _ => 'Each student can see their own marks.',
                  },
                  style: type.body.copyWith(color: context.colors.inkSoft),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 28),
                if (other != null) ...[
                  AppButton(
                    'Mark ${other.classId}, ${other.title}',
                    wide: true,
                    onPressed: () => onNext(other.id),
                  ),
                  const SizedBox(height: 6),
                  Text('${Fmt.count(left, 'page')} waiting', style: type.small),
                  const SizedBox(height: 14),
                ],
                AppButton(
                  'Done',
                  wide: true,
                  kind: other == null ? ButtonKind.primary : ButtonKind.soft,
                  onPressed: () => Navigator.maybePop(context),
                ),
                SizedBox(height: 20 + MediaQuery.paddingOf(context).bottom),
              ],
            ),
          ),
        );
      },
    );
  }
}
