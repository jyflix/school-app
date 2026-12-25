import 'package:material_ui/material_ui.dart';

import 'feedback.dart';

/// Asks before going back throws away what someone has typed into a form.
///
/// A form that has sent its answer closes with `Navigator.pop`, which does not
/// ask.
class KeepWriting extends StatefulWidget {
  const KeepWriting({
    super.key,
    required this.fields,
    this.begun,
    this.loss = 'What you wrote will be lost.',
    this.stay = 'Keep writing',
    required this.child,
  });

  /// Where they write. The form may add to them as it grows.
  final List<TextEditingController> fields;

  /// Whether going back would lose anything, for a form that can save without
  /// closing or that holds more than text. Without it, any change to [fields]
  /// counts.
  final ValueGetter<bool>? begun;

  /// What going back costs.
  final String loss;

  /// The answer that goes on with the form.
  final String stay;
  final Widget child;

  @override
  State<KeepWriting> createState() => _KeepWritingState();
}

class _KeepWritingState extends State<KeepWriting> {
  /// What the fields said when the form opened.
  late final Map<TextEditingController, String> _first;

  bool get _begun =>
      widget.begun?.call() ??
      widget.fields.any((f) => f.text.trim() != (_first[f] ?? ''));

  Future<void> _ask() async {
    // A page may hold several of these, and one question is enough.
    if (!_begun || !ModalRoute.of(context)!.isCurrent) return;
    final leave = await confirm(
      context,
      title: 'Leave without finishing?',
      message: widget.loss,
      action: 'Leave',
      cancel: widget.stay,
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
