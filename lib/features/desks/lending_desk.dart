import 'package:material_ui/material_ui.dart';

import '../../core/core.dart';
import '../../data/data.dart';
import 'lending.dart';
import 'returns.dart';

/// The library desk: lending on one side, taking back on the other.
class LendingDesk extends StatefulWidget {
  const LendingDesk({super.key, this.bookId, this.takingBack = false});

  /// Starts with this book on the desk.
  final String? bookId;

  /// Starts on the taking back side.
  final bool takingBack;

  @override
  State<LendingDesk> createState() => _LendingDeskState();
}

class _LendingDeskState extends State<LendingDesk> {
  late bool _back = widget.takingBack;

  /// Who to look for when someone at their limit has to bring a book back.
  Person? _from;

  @override
  Widget build(BuildContext context) {
    final sides = Segments<bool>(
      options: const [(false, 'Lend'), (true, 'Take back')],
      value: _back,
      onChanged: (back) => setState(() {
        _back = back;
        _from = null;
      }),
    );
    return _back
        ? ReturnsPage(sides: sides, from: _from)
        : LendPage(
            sides: sides,
            bookId: widget.bookId,
            onTakeBackFrom: (person) => setState(() {
              _from = person;
              _back = true;
            }),
          );
  }
}
