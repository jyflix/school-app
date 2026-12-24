import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/core.dart';
import '../../data/data.dart';
import 'pass_code.dart';
import 'pass_ticket.dart';

/// Checks a gate pass: type the six digits, see who is leaving with whom, and
/// slide to let them go.
class PassCheck extends StatefulWidget {
  const PassCheck({super.key, this.expecting});

  /// The pass someone is here with, when that is already known. Only its own
  /// code will do.
  final String? expecting;

  @override
  State<PassCheck> createState() => _PassCheckState();
}

class _PassCheckState extends State<PassCheck>
    with SingleTickerProviderStateMixin {
  /// Lets the sixth digit land, checks the code, then clears it if it is wrong.
  late final AnimationController _verdict =
      AnimationController(
          vsync: this,
          duration: const Duration(milliseconds: 1050),
        )
        ..addListener(() {
          if (!_checked && _verdict.value >= .3) _check();
        })
        ..addStatusListener((s) {
          if (s.isCompleted) _clear();
        });
  bool _checked = false;

  String _code = '';

  /// The pass whose code was typed.
  String? _passId;

  /// Why the last code was refused.
  String? _why;
  int _refusals = 0;

  /// Changes for every pass, so each gets a fresh slider.
  int _round = 0;

  @override
  void initState() {
    super.initState();
    final pass = context.read<FrontDeskStore>().pass(widget.expecting ?? '');
    // Nothing left to check once they have gone.
    if (pass?.state == PassState.used) {
      _passId = pass!.id;
      _code = pass.code;
    }
  }

  @override
  void dispose() {
    _verdict.dispose();
    super.dispose();
  }

  void _type(String digit) {
    if (_passId != null) return;
    // Whoever is already retyping need not wait for the wrong code to clear.
    final code = _code.length == CodePlaces.length ? digit : '$_code$digit';
    if (_code.length == CodePlaces.length && !_checked) return;
    _verdict.stop();
    setState(() {
      _code = code;
      _why = null;
    });
    if (code.length < CodePlaces.length) return;
    _checked = false;
    context.calm ? _verdict.value = 1 : _verdict.forward(from: 0);
  }

  void _delete() {
    if (_code.isEmpty || _verdict.isAnimating) return;
    setState(() => _code = _code.substring(0, _code.length - 1));
  }

  void _check() {
    _checked = true;
    final found = context.read<FrontDeskStore>().verify(_code);
    if (found != null &&
        (widget.expecting == null || widget.expecting == found.id)) {
      _verdict.stop();
      Haptic.success(context);
      setState(() => _passId = found.id);
      return;
    }
    Haptic.warn(context);
    setState(() {
      _why = _reason();
      _refusals++;
    });
  }

  void _clear() {
    if (_passId == null) setState(() => _code = '');
  }

  String _reason() {
    final fmt = context.fmt;
    final pass = context
        .read<FrontDeskStore>()
        .passes()
        .where((p) => p.code == _code)
        .firstOrNull;
    return switch (pass) {
      null =>
        'No pass has that code. Check each digit, or ask them to open the pass '
            'again.',
      GatePass(state: PassState.used, :final usedAt?) =>
        'That pass was already used ${fmt.dayInline(usedAt)} at '
            '${fmt.time(usedAt)}.',
      GatePass(state: PassState.cancelled) =>
        'That pass was cancelled. Call home before anyone leaves.',
      GatePass(:final pickupAt) when !sameDay(pickupAt, fmt.now) =>
        'That pass is for ${fmt.dayInline(pickupAt)}, not for today.',
      GatePass(:final studentId) =>
        'That code is for '
            '${context.read<DirectoryStore>().nameOf(studentId)}, not for this '
            'pass.',
    };
  }

  void _another() => setState(() {
    _passId = null;
    _code = '';
    _why = null;
    _round++;
  });

  @override
  Widget build(BuildContext context) {
    final desk = context.watch<FrontDeskStore>();
    final checked = _passId == null ? null : desk.pass(_passId!);
    final expecting = widget.expecting == null
        ? null
        : desk.pass(widget.expecting!);
    final shown = checked ?? expecting;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Shake(
          trigger: _refusals,
          child: PassTicket(
            pass: shown,
            stamp: checked == null ? null : passStamp(context, checked),
            stub: CodePlaces(_code, waiting: checked == null),
          ),
        ),
        Unfold(
          open: checked == null,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Room for two lines, so the keys stay put when a code is refused.
              Container(
                constraints: BoxConstraints(
                  minHeight: MediaQuery.textScalerOf(context).scale(52) + 20,
                ),
                alignment: Alignment.center,
                child: Semantics(
                  liveRegion: true,
                  child: Swap(
                    value: _why,
                    alignment: Alignment.center,
                    child: _why == null
                        ? Text(
                            'Type the six digits on their pass.',
                            textAlign: TextAlign.center,
                            style: context.type.body,
                          )
                        : _Refusal(_why!),
                  ),
                ),
              ),
              Keypad(onKey: _type, onBack: _delete),
            ],
          ),
        ),
        Unfold(
          open: checked != null,
          child: checked == null
              ? const SizedBox(width: double.infinity)
              : _LetGo(
                  checked,
                  key: ValueKey(_round),
                  onAnother: widget.expecting == null ? _another : null,
                ),
        ),
      ],
    );
  }
}

class _Refusal extends StatelessWidget {
  const _Refusal(this.why);

  final String why;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisAlignment: MainAxisAlignment.center,
    crossAxisAlignment: CrossAxisAlignment.start,
    spacing: 8,
    children: [
      Icon(
        Symbols.error_rounded,
        fill: 1,
        size: 21,
        color: context.colors.badText,
      ),
      Flexible(
        child: Text(
          why,
          style: context.type.body.copyWith(color: context.colors.badText),
        ),
      ),
    ],
  );
}

/// The last look before someone leaves, and the slider that lets them.
class _LetGo extends StatelessWidget {
  const _LetGo(this.pass, {super.key, required this.onAnother});

  final GatePass pass;
  final VoidCallback? onAnother;

  @override
  Widget build(BuildContext context) {
    final type = context.type;
    final fmt = context.fmt;
    final name = context
        .read<DirectoryStore>()
        .student(pass.studentId)
        .firstName;
    final gone = pass.state == PassState.used;
    final early = pass.pickupAt.difference(fmt.now).inMinutes;
    return Padding(
      // The torn stub hangs lower than the ticket did.
      padding: EdgeInsets.only(top: gone ? 42 : 22),
      child: Swap(
        value: gone,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: gone
              ? [
                  Text(
                    '$name has left with ${pass.pickupBy}',
                    style: type.heading,
                  ),
                  const SizedBox(height: 4),
                  Text("$name's family has a notification.", style: type.body),
                  if (onAnother != null) ...[
                    const SizedBox(height: 18),
                    AppButton(
                      'Check another pass',
                      wide: true,
                      kind: ButtonKind.soft,
                      onPressed: onAnother,
                    ),
                  ],
                ]
              : [
                  Text('Is this ${pass.pickupBy}?', style: type.heading),
                  const SizedBox(height: 4),
                  Text(
                    early > 20
                        ? 'They are ${Fmt.minutes(early)} early. Ask for '
                              'something with their name on it.'
                        : 'Ask for something with their name on it.',
                    style: type.body,
                  ),
                  const SizedBox(height: 16),
                  SlideAction(
                    'Let $name go',
                    icon: Symbols.door_open_rounded,
                    onDone: () =>
                        context.read<FrontDeskStore>().release(pass.id),
                  ),
                  if (onAnother != null) ...[
                    const SizedBox(height: 8),
                    AppButton(
                      'Not now',
                      wide: true,
                      kind: ButtonKind.plain,
                      onPressed: onAnother,
                    ),
                  ],
                ],
        ),
      ),
    );
  }
}
