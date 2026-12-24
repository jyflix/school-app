import 'package:material_ui/material_ui.dart';

import '../../core/core.dart';

/// What is wrong with the field above. It is always on the page and takes no
/// room until it has something to say, so nothing below it is built again.
class FieldProblem extends StatelessWidget {
  const FieldProblem(this.text, {super.key, required this.show});

  final String text;
  final bool show;

  @override
  Widget build(BuildContext context) => Unfold(
    open: show,
    child: Container(
      width: double.infinity,
      padding: const EdgeInsets.only(top: 8),
      child: Semantics(
        liveRegion: true,
        child: Text(
          text,
          style: context.type.small.copyWith(color: context.colors.badText),
        ),
      ),
    ),
  );
}
