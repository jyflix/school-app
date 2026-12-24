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
  final String place;

  /// What is written by hand.
  final String chalk;

  /// The time on the stamp, or null while the register is open.
  final String? takenAt;

  /// The wooden frame and the shelf below it.
  static Color wood(Palette p) =>
      p.isDark ? const Color(0xFF7D5E41) : const Color(0xFFC79B6C);

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    final type = context.type;
    return Column(
      children: [
        Container(
          width: double.infinity,
          padding: const EdgeInsets.fromLTRB(16, 10, 14, 12),
          decoration: BoxDecoration(
            color: p.hillShade,
            borderRadius: BorderRadius.circular(Corners.control),
            border: Border.all(color: wood(p), width: 6),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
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
              const SizedBox(height: 6),
              Swap(
                value: chalk,
                child: Text(
                  chalk,
                  style: type.pen.copyWith(
                    color: Colors.white,
                    fontSize: 18,
                    height: 1.25,
                  ),
                ),
              ),
            ],
          ),
        ),
        const _Shelf(),
      ],
    );
  }
}

/// The shelf under the board, with the chalk and the duster on it.
class _Shelf extends StatelessWidget {
  const _Shelf();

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
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(40, 4, 40, 0),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.end,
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
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(3),
                  ),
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
          ),
        ),
        Container(
          height: 6,
          margin: const EdgeInsets.symmetric(horizontal: 14),
          decoration: BoxDecoration(
            color: wood,
            borderRadius: BorderRadius.circular(3),
          ),
        ),
      ],
    );
  }
}
