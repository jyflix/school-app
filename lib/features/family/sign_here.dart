import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/core.dart';
import '../../data/data.dart';
import 'family_bits.dart';
import 'ink.dart';
import 'slip_letter.dart';

/// Whether a drawing is long enough to be a signature and not a stray touch.
/// A screen reader can only tap, so one touch is enough there.
bool isSigned(BuildContext context, List<PenStroke> ink) {
  if (MediaQuery.accessibleNavigationOf(context)) return ink.isNotEmpty;
  var length = 0.0;
  for (final s in ink) {
    for (var i = 2; i + 1 < s.points.length; i += 2) {
      final dx = s.points[i] - s.points[i - 2];
      final dy = s.points[i + 1] - s.points[i - 1];
      length += math.sqrt(dx * dx + dy * dy);
    }
  }
  return length > .12;
}

/// Room under the signature line for a button, on a letter being signed. A signed
/// one leaves it empty.
double _toolsHeight(BuildContext context) =>
    46 * MediaQuery.textScalerOf(context).scale(1).clamp(1, 1.6);

/// The foot of a letter: two boxes to tick and a line to sign on.
class SignHere extends StatefulWidget {
  const SignHere({
    super.key,
    required this.agree,
    required this.ink,
    required this.tried,
    required this.refused,
    required this.last,
    required this.onAgree,
    required this.onInk,
  });

  final bool? agree;
  final List<PenStroke> ink;

  /// Set after a first try, so that what is missing is named.
  final bool tried;

  /// Counts the tries that were turned down.
  final int refused;

  /// How they signed last time, or empty.
  final List<PenStroke> last;
  final ValueChanged<bool> onAgree;
  final ValueChanged<List<PenStroke>> onInk;

  @override
  State<SignHere> createState() => _SignHereState();
}

class _SignHereState extends State<SignHere> {
  /// Writing out the last signature again.
  bool _replaying = false;

  void _useLast() {
    setState(() => _replaying = !context.calm);
    widget.onInk(widget.last);
  }

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    final type = context.type;
    final me = context.watch<SessionStore>().me;
    final empty = widget.ink.isEmpty;
    final unsigned = widget.tried && !isSigned(context, widget.ink);
    final undecided = widget.tried && widget.agree == null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Shake(
          trigger: undecided ? widget.refused : 0,
          child: Column(
            children: [
              TickBox(
                'I agree',
                ticked: widget.agree == true,
                onTap: () => widget.onAgree(true),
              ),
              TickBox(
                'I do not agree',
                ticked: widget.agree == false,
                onTap: () => widget.onAgree(false),
              ),
            ],
          ),
        ),
        if (undecided) const ProblemLine('Tick one of the two boxes.'),
        const SizedBox(height: 6),
        Shake(
          trigger: unsigned ? widget.refused : 0,
          child: SignatureLine(
            name: me.name,
            on: context.fmt.now,
            child: AspectRatio(
              aspectRatio: signatureRatio,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  if (empty)
                    Align(
                      alignment: AlignmentDirectional.bottomStart,
                      child: Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Row(
                          children: [
                            Icon(
                              Symbols.close_rounded,
                              size: 22,
                              color: unsigned ? p.badText : p.inkSoft,
                            ),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                unsigned
                                    ? 'Your signature is missing. Draw it '
                                          'here with a finger.'
                                    : 'Sign here with your finger',
                                style: type.small.copyWith(
                                  color: unsigned ? p.badText : p.inkSoft,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  if (_replaying)
                    PenReplay(
                      widget.ink,
                      color: wetInk(p),
                      width: 3.9,
                      delay: Motion.quick,
                      onDone: () => setState(() => _replaying = false),
                    ),
                  PenPad(
                    label: 'Signature. Draw with one finger',
                    strokes: _replaying ? const [] : widget.ink,
                    color: wetInk(p),
                    width: 3.9,
                    enabled: !_replaying,
                    onChanged: widget.onInk,
                  ),
                ],
              ),
            ),
          ),
        ),
        if (unsigned && !empty)
          const ProblemLine('That is very short. Clear it and sign again.'),
        const SizedBox(height: 4),
        SizedBox(
          height: _toolsHeight(context),
          child: Swap(
            value: empty,
            child: empty
                ? widget.last.isEmpty
                      ? const SizedBox.shrink()
                      : AppButton(
                          'Use my last signature',
                          small: true,
                          kind: ButtonKind.plain,
                          icon: Symbols.history_edu_rounded,
                          onPressed: _useLast,
                        )
                : AppButton(
                    'Clear',
                    small: true,
                    kind: ButtonKind.plain,
                    icon: Symbols.ink_eraser_rounded,
                    onPressed: () {
                      setState(() => _replaying = false);
                      widget.onInk(const []);
                    },
                  ),
          ),
        ),
      ],
    );
  }
}

/// The same foot once it is signed. It takes up the same room, so that the
/// letter does not jump when it is.
class SignedFoot extends StatelessWidget {
  const SignedFoot({
    super.key,
    required this.agreed,
    required this.name,
    required this.on,
    required this.signature,
  });

  final bool agreed;
  final String name;
  final DateTime on;
  final Widget signature;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    mainAxisSize: MainAxisSize.min,
    children: [
      TickBox('I agree', ticked: agreed),
      TickBox('I do not agree', ticked: !agreed),
      const SizedBox(height: 6),
      SignatureLine(name: name, on: on, child: signature),
      SizedBox(height: 4 + _toolsHeight(context)),
    ],
  );
}
