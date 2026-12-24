import 'package:material_ui/material_ui.dart';

import '../../core/core.dart';

/// Asks before going back throws away what someone has written.
class KeepWriting extends StatelessWidget {
  const KeepWriting({super.key, required this.begun, required this.child});

  /// Whether there is anything to lose.
  final bool begun;
  final Widget child;

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !begun,
    onPopInvokedWithResult: (popped, _) async {
      if (popped) return;
      final leave = await confirm(
        context,
        title: 'Leave without finishing?',
        message: 'What you wrote will be lost.',
        action: 'Leave',
        cancel: 'Keep writing',
        danger: true,
      );
      if (leave && context.mounted) Navigator.pop(context);
    },
    child: child,
  );
}
