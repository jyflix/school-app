import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/core.dart';

/// An address that may break before the @ and after a dot when it is too long
/// for one line, rather than in the middle of a word.
String breakable(String email) =>
    email.replaceAll('.', '.\u200B').replaceFirst('@', '\u200B@');

/// Something written down that can be changed where it stands: tap the row and
/// it turns into a field.
class EditRow extends StatefulWidget {
  const EditRow({
    super.key,
    required this.label,
    required this.value,
    required this.icon,
    required this.onSave,
    this.shown,
    this.problem,
    this.help,
    this.keyboard,
    this.formatters,
    this.maxLength,
    this.capitalization = TextCapitalization.none,
  });

  final String label;
  final String value;
  final IconData icon;
  final ValueChanged<String> onSave;

  /// How [value] reads in the row, when that is not quite the same.
  final String? shown;

  /// Says what is wrong with what was typed, or null when it can be saved.
  final String? Function(String text)? problem;

  /// A line below the field, worked out from what is typed.
  final String? Function(String text)? help;
  final TextInputType? keyboard;
  final List<TextInputFormatter>? formatters;
  final int? maxLength;
  final TextCapitalization capitalization;

  @override
  State<EditRow> createState() => _EditRowState();
}

class _EditRowState extends State<EditRow> {
  final _text = TextEditingController();
  bool _open = false;
  bool _checked = false;

  /// Shows a tick in place of the pen after a change.
  bool _saved = false;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  void _edit() => setState(() {
    _text.text = widget.value;
    _open = true;
    _checked = false;
    _saved = false;
  });

  void _save() {
    final text = _text.text.trim();
    if (widget.problem?.call(text) != null) {
      Haptic.warn(context);
      setState(() => _checked = true);
      return;
    }
    if (text != widget.value) {
      widget.onSave(text);
      Haptic.success(context);
      _saved = true;
    }
    setState(() => _open = false);
  }

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    final text = _text.text.trim();
    return Resize(
      child: !_open
          ? RowTile(
              key: const ValueKey('row'),
              leading: IconMark(widget.icon, quiet: true),
              title: widget.value.isEmpty
                  ? 'Not set'
                  : widget.shown ?? widget.value,
              // An address has to fit in two lines.
              titleStyle: widget.shown != null && context.cramped
                  ? context.type.row.copyWith(fontSize: 13.5)
                  : null,
              subtitle: widget.label,
              trailing: _saved
                  ? DrawnTick(color: p.good)
                  : Icon(Symbols.edit_rounded, size: 22, color: p.inkFaint),
              label: '${widget.label}: ${widget.value}. Tap to change',
              onTap: _edit,
            )
          : Padding(
              key: const ValueKey('field'),
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: KeepWriting(
                fields: [_text],
                begun: () => _text.text.trim() != widget.value,
                child: Reveal(
                  from: const Offset(0, 6),
                  duration: Motion.base,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      AppField(
                        label: widget.label,
                        controller: _text,
                        icon: widget.icon,
                        autofocus: true,
                        action: TextInputAction.done,
                        keyboard: widget.keyboard,
                        formatters: widget.formatters,
                        maxLength: widget.maxLength,
                        capitalization: widget.capitalization,
                        error: _checked ? widget.problem?.call(text) : null,
                        help: widget.help?.call(text),
                        onChanged: (_) => setState(() {}),
                        onSubmitted: (_) => _save(),
                      ),
                      const SizedBox(height: 10),
                      EditActions(
                        onSave: _save,
                        onCancel: () => setState(() => _open = false),
                      ),
                    ],
                  ),
                ),
              ),
            ),
    );
  }
}

/// Save, or leave it as it was.
class EditActions extends StatelessWidget {
  const EditActions({super.key, required this.onSave, required this.onCancel});

  final VoidCallback onSave;
  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisAlignment: MainAxisAlignment.end,
    spacing: 6,
    children: [
      AppButton(
        'Cancel',
        kind: ButtonKind.plain,
        small: true,
        onPressed: onCancel,
      ),
      AppButton('Save', small: true, onPressed: onSave),
    ],
  );
}
