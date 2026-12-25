import 'package:material_ui/material_ui.dart';

import '../../core/core.dart';

/// The board at the front of the room.
///
/// It says which class and day this is, what to do in chalk, and wears the
/// stamp once the register is taken.
class RegisterBoard extends StatelessWidget {
  const RegisterBoard({
    super.key,
    required this.title,
    required this.place,
    required this.chalk,
    this.takenAt,
  });

  /// The class, as short as it is written on a real board.
  final String title;

  /// The room and the day, on a line each.
  final String place;

  /// What is written by hand, if anything.
  final String? chalk;

  /// What the stamp says of when it was taken. Null while the register is open.
  final String? takenAt;

  static const _frame = 6.0;

  /// The wooden frame.
  static Color wood(Palette p) =>
      p.isDark ? const Color(0xFF7D5E41) : const Color(0xFFC79B6C);

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    final type = context.type;
    return Stack(
      children: [
        Container(
          width: double.infinity,
          padding: const EdgeInsets.fromLTRB(16, 10, 14, 13),
          decoration: BoxDecoration(
            color: p.hillShade,
            borderRadius: BorderRadius.circular(Corners.control),
            border: Border.all(color: wood(p), width: _frame),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // The stamp is taller than the words, so the class makes room.
              Resize(
                clip: Clip.none,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      // Beside each other, unless the words are too large.
                      child: Wrap(
                        spacing: 12,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Swap(
                            value: title,
                            child: Text(
                              title,
                              style: type.display.copyWith(
                                color: Colors.white,
                                fontSize: 36,
                                height: 1.1,
                              ),
                            ),
                          ),
                          Swap(
                            value: place,
                            child: Text(
                              place,
                              style: type.small.copyWith(color: Colors.white),
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (takenAt case final time?)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(8, 8, 2, 0),
                        child: Stamp(
                          'TAKEN',
                          key: ValueKey((title, place)),
                          detail: time,
                          size: 21,
                          angle: -.1,
                          color: Colors.white,
                        ),
                      ),
                  ],
                ),
              ),
              Unfold(
                open: chalk != null,
                child: Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Swap(
                    value: chalk,
                    child: Text(
                      chalk ?? '',
                      style: type.pen.copyWith(
                        color: Colors.white,
                        fontSize: 18,
                        height: 1.25,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        const PositionedDirectional(end: 34, bottom: _frame, child: _Chalks()),
      ],
    );
  }
}

/// The chalk and the duster, on the lower edge of the frame.
class _Chalks extends StatelessWidget {
  const _Chalks();

  static const _pink = Color(0xFFE5897A);
  static const _blue = Color(0xFF7FA5DC);

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    final wood = RegisterBoard.wood(p);
    Widget chalk(double length, Color color) => Container(
      width: length,
      height: 5,
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(1.5),
      ),
    );
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      spacing: 7,
      children: [
        chalk(20, _pink),
        chalk(12, _blue),
        // A wooden back on dark felt.
        Container(
          width: 36,
          height: 11,
          alignment: Alignment.topCenter,
          decoration: BoxDecoration(
            color: p.inkSoft,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(3)),
          ),
          child: Container(
            height: 6,
            decoration: BoxDecoration(
              color: wood,
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(3),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
