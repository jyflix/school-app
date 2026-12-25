import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/core.dart';
import '../../data/data.dart';

/// The box for writing a message, with a paper plane that takes off when it is
/// sent.
class Composer extends StatefulWidget {
  const Composer({
    super.key,
    required this.about,
    required this.hint,
    required this.onSend,
    this.quick = const [],
  });

  /// The conversation or request. What was typed and not sent is there again
  /// the next time it is opened.
  final String about;
  final String hint;
  final ValueChanged<String> onSend;

  /// Short replies offered while the box is empty.
  final List<String> quick;

  @override
  State<Composer> createState() => _ComposerState();
}

class _ComposerState extends State<Composer>
    with SingleTickerProviderStateMixin {
  late final TextEditingController _text;
  final _focus = FocusNode();
  late final AnimationController _launch = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 520),
    value: 1,
  );

  @override
  void initState() {
    super.initState();
    final drafts = context.read<ChatStore>().drafts;
    final draft = '${widget.about}/${context.read<SessionStore>().me.id}';
    _text = TextEditingController(text: drafts[draft]);
    _text.addListener(() => drafts[draft] = _text.text);
  }

  @override
  void dispose() {
    _text.dispose();
    _focus.dispose();
    _launch.dispose();
    super.dispose();
  }

  void _send([String? quick]) {
    final text = (quick ?? _text.text).trim();
    if (text.isEmpty) return;
    if (quick == null) _text.clear();
    if (!context.calm) _launch.forward(from: 0);
    Haptic.success(context);
    widget.onSend(text);
  }

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    final side = PageFrame.margin(context) - 6;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: p.canvas,
        border: Border(top: BorderSide(color: p.line)),
      ),
      child: SafeArea(
        top: false,
        child: ValueListenableBuilder(
          valueListenable: _text,
          builder: (context, value, _) {
            final ready = value.text.trim().isNotEmpty;
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                Unfold(
                  open: widget.quick.isNotEmpty && value.text.isEmpty,
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    padding: EdgeInsets.fromLTRB(side, 10, side, 0),
                    child: Row(
                      spacing: 8,
                      children: [
                        for (final q in widget.quick)
                          ChoicePill(q, selected: false, onTap: () => _send(q)),
                      ],
                    ),
                  ),
                ),
                Padding(
                  padding: EdgeInsets.fromLTRB(side, 10, side, 10),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Expanded(child: _field(context)),
                      const SizedBox(width: 8),
                      _button(context, ready),
                    ],
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _field(BuildContext context) {
    final p = context.colors;
    final type = context.type;
    return TextField(
      controller: _text,
      focusNode: _focus,
      minLines: 1,
      maxLines: 5,
      textCapitalization: TextCapitalization.sentences,
      keyboardType: TextInputType.multiline,
      inputFormatters: [LengthLimitingTextInputFormatter(2000)],
      style: type.body.copyWith(height: 1.35),
      decoration: InputDecoration(
        hintText: widget.hint,
        hintMaxLines: 1,
        hintStyle: type.body.copyWith(color: p.inkFaint, height: 1.35),
        filled: true,
        fillColor: p.surface,
        isDense: true,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 18,
          vertical: 13,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(25),
          borderSide: BorderSide.none,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(25),
          borderSide: BorderSide.none,
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(25),
          borderSide: BorderSide(color: p.accent, width: 2),
        ),
      ),
    );
  }

  Widget _button(BuildContext context, bool ready) {
    final p = context.colors;
    return Pressable(
      onTap: ready ? _send : null,
      label: 'Send',
      excludeChildSemantics: true,
      haptic: false,
      dip: .86,
      radius: 25,
      child: AnimatedContainer(
        duration: context.motion(Motion.base),
        width: 50,
        height: 50,
        decoration: BoxDecoration(
          color: ready ? p.accent : p.surface,
          shape: BoxShape.circle,
        ),
        child: ClipOval(
          child: AnimatedBuilder(
            animation: _launch,
            builder: (context, _) {
              final t = _launch.value;
              // Leaves through the top right, then another glides in.
              final away = t < .5;
              final k = away
                  ? Curves.easeIn.transform(t * 2)
                  : 1 - Motion.enter.transform(t * 2 - 1);
              return Transform.translate(
                offset: Offset(
                  away ? 34 * k : -30 * k,
                  away ? -34 * k : 30 * k,
                ),
                child: Icon(
                  Symbols.send_rounded,
                  size: 24,
                  fill: 1,
                  color: ready || (away && t > 0) ? p.onAccent : p.inkFaint,
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}
