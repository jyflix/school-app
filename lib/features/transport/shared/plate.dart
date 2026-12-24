import 'package:material_ui/material_ui.dart';

import '../../../core/core.dart';

/// A bus's number plate, the way it looks on the bus.
class Plate extends StatelessWidget {
  const Plate(this.number, {super.key, this.size = 17});

  final String number;
  final double size;

  static const _paper = Color(0xFFFFFFFF);
  static const _letters = Color(0xFF171B26);

  @override
  Widget build(BuildContext context) => Semantics(
    label: 'Number plate $number',
    excludeSemantics: true,
    child: Container(
      padding: EdgeInsets.symmetric(
        horizontal: size * .55,
        vertical: size * .22,
      ),
      decoration: BoxDecoration(
        color: _paper,
        borderRadius: BorderRadius.circular(size * .32),
        border: Border.all(color: _letters, width: size * .1),
      ),
      child: Text(
        number,
        maxLines: 1,
        style: context.type.number.copyWith(
          fontSize: size,
          height: 1.15,
          color: _letters,
          fontWeight: FontWeight.w700,
          letterSpacing: size * .06,
        ),
      ),
    ),
  );
}
