import 'package:material_ui/material_ui.dart';

import 'feedback.dart';

/// Asks before going back throws away what someone has typed into a form.
///
/// A form that has sent its answer closes with `Navigator.pop`, which does not
/// ask.
class KeepWriting extends StatefulWidget {
  const KeepWriting({super.key, required this.fields, required this.child});

  /// Where they write. The form may add to them as it grows.
  final List<TextEditingController> fields;
  final Widget child;

  @override
  State<KeepWriting> createState() => _KeepWritingState();
}

class _KeepWritingState extends State<KeepWriting> {
  /// What the fields said when the form opened.
  late final Map<TextEditingController, String> _first;

  bool get _begun =>
      widget.fields.any((f) => f.text.trim() != (_first[f] ?? ''));

  Future<void> _ask() async {
    final leave = await confirm(
      context,
      title: 'Leave without finishing?',
      message: 'What you wrote will be lost.',
      action: 'Leave',
      cancel: 'Keep writing',
      danger: true,
    );
    if (leave && mounted) Navigator.pop(context);
  }

  @override
  void initState() {
    super.initState();
    _first = {for (final f in widget.fields) f: f.text.trim()};
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge(widget.fields),
    builder: (context, child) => PopScope(
      canPop: !_begun,
      onPopInvokedWithResult: (popped, _) {
        if (!popped) _ask();
      },
      child: child!,
    ),
    child: widget.child,
  );
}
