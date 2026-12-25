import 'package:material_ui/material_ui.dart';

import '../../core/core.dart';
import '../../data/data.dart';
import 'register_board.dart';
import 'register_list.dart';
import 'register_room.dart';
import 'register_sheet.dart';

/// The classroom, edge to edge: the wall with its board, and the class facing
/// it.
class RegisterStage extends StatelessWidget {
  const RegisterStage({
    super.key,
    required this.sheet,
    required this.room,
    required this.takenBy,
    required this.listed,
    required this.wave,
    required this.rippling,
    required this.onMark,
    required this.onChoose,
    required this.onEveryone,
  });

  final RegisterSheet sheet;

  /// Where the class is, such as `Lab 2`.
  final String room;

  /// Who took it, in words. Null while the register is open.
  final String? takenBy;

  /// Rows in place of seats.
  final bool listed;
  final Animation<double> wave;
  final Set<String> rippling;
  final void Function(Student student, AttendanceMark mark) onMark;
  final ValueChanged<Student> onChoose;
  final VoidCallback onEveryone;

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    final fmt = context.fmt;
    final side = PageFrame.margin(context);
    final taken = sheet.saved;
    final floor = listed ? p.canvas : p.surface;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: EdgeInsets.fromLTRB(side, 14, side, 9),
          // The skirting, where the wall meets the floor.
          decoration: BoxDecoration(
            color: p.wash,
            border: Border(
              bottom: BorderSide(color: p.tint(p.accent, .3), width: 4),
            ),
          ),
          child: RegisterBoard(
            title: sheet.schoolClass.id,
            place: '$room\n${fmt.weekday(sheet.date)}',
            takenAt: switch (taken?.takenAt) {
              null => null,
              final at when sameDay(at, sheet.date) => fmt.time(at),
              // Taken later. Only one week is shown, so the day needs no date.
              final at => '${fmt.dayName(at)} ${fmt.time(at)}',
            },
            chalk: taken != null
                ? 'Taken by $takenBy'
                // Rows have a button for each mark and need no telling.
                : listed
                ? null
                : 'Tap for late, again for absent',
          ),
        ),
        AnimatedContainer(
          duration: context.motion(Motion.base),
          color: floor,
          padding: EdgeInsets.fromLTRB(side, 12, side, 18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SwapBlock(
                value: listed,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (listed)
                      RegisterList(sheet: sheet, onPick: onMark)
                    else
                      RegisterRoom(
                        sheet: sheet,
                        wave: wave,
                        rippling: rippling,
                        onTap: (s) => onMark(s, sheet.next(s.id)),
                        onHold: onChoose,
                      ),
                    if (sheet.hasArrivals)
                      Padding(
                        padding: const EdgeInsets.only(top: 4, bottom: 4),
                        child: Text(
                          taken == null
                              ? 'The front desk logged who came in late, so '
                                    'they are filled in for you.'
                              : 'Times are from the front desk.',
                          textAlign: listed
                              ? TextAlign.start
                              : TextAlign.center,
                          style: context.type.small,
                        ),
                      ),
                    if (!listed) ...[
                      const SizedBox(height: 4),
                      Text(
                        taken == null
                            ? 'Hold a seat to choose its mark.'
                            : 'Tap a seat to correct it, or hold it to choose.',
                        textAlign: TextAlign.center,
                        style: context.type.small,
                      ),
                    ],
                  ],
                ),
              ),
              Unfold(
                open: taken == null,
                child: Padding(
                  padding: const EdgeInsets.only(top: 14),
                  child: Center(
                    child: _TheRest(
                      waiting: sheet.waiting.isNotEmpty,
                      exceptions: sheet.hasExceptions,
                      onEveryone: onEveryone,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Ticks everyone who has not been marked, for after the class has been looked
/// over. Then it says that the room is done.
///
/// It is quiet, because saving is what finishes the job, and does the same.
class _TheRest extends StatelessWidget {
  const _TheRest({
    required this.waiting,
    required this.exceptions,
    required this.onEveryone,
  });

  /// Whether anyone is still to be ticked.
  final bool waiting;
  final bool exceptions;
  final VoidCallback onEveryone;

  @override
  Widget build(BuildContext context) => ConstrainedBox(
    constraints: const BoxConstraints(minHeight: 44),
    child: AnimatedSwitcher(
      duration: context.motion(Motion.base),
      // One leaves before the other arrives, so their words never overlap.
      switchInCurve: const Interval(.5, 1),
      switchOutCurve: const Interval(.5, 1),
      transitionBuilder: crossFade,
      child: waiting
          ? AppButton(
              exceptions ? 'Everyone else is here' : 'Everyone is here',
              key: ValueKey(exceptions),
              icon: Symbols.done_all_rounded,
              kind: ButtonKind.soft,
              small: true,
              onPressed: onEveryone,
            )
          : Row(
              key: const ValueKey('done'),
              mainAxisSize: MainAxisSize.min,
              children: [
                const DrawnTick(size: 24),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    'Everyone is marked',
                    style: context.type.heading,
                  ),
                ),
              ],
            ),
    ),
  );
}
