import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/core.dart';
import '../../data/data.dart';
import 'pass_code.dart';
import 'pass_ticket.dart';

/// Checks a gate pass: type the six digits, see who is leaving with whom, and
/// slide to let them go.
///
/// It hands the page two pieces to put in place. The ticket scrolls with the
/// page. The foot is what a thumb does next, and stays at the bottom, so that no
/// key is ever below the edge of the screen.
class PassCheck extends StatefulWidget {
  const PassCheck({super.key, this.expecting, required this.builder});

  /// The pass someone is here with, when that is already known. Only its own
  /// code will do.
  final String? expecting;

  final Widget Function(BuildContext context, Widget ticket, Widget? foot)
  builder;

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

  /// Whether someone was let go from here, just now.
  bool _released = false;

  final _places = GlobalKey();
  final _gone = GlobalKey();

  @override
  void initState() {
    super.initState();
    final pass = context.read<FrontDeskStore>().pass(widget.expecting ?? '');
    // Nothing left to check once they have gone.
    if (pass?.state == PassState.used) {
      _passId = pass!.id;
      _code = pass.code;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) => _showPlaces());
  }

  /// On a short screen, brings the digits above the keys.
  void _showPlaces() {
    final places = _places.currentContext?.findRenderObject();
    if (!mounted || places == null || !places.attached) return;
    places.showOnScreen(
      rect: places.paintBounds.inflate(18),
      duration: context.motion(Motion.slow),
      curve: Motion.enter,
    );
  }

  /// Brings the word that they have left above the foot, down to its last line.
  void _showGone() => WidgetsBinding.instance.addPostFrameCallback((_) {
    final gone = _gone.currentContext?.findRenderObject();
    if (!mounted || gone == null || !gone.attached) return;
    gone.showOnScreen(
      rect: gone.paintBounds.inflate(18),
      duration: context.motion(Motion.slow),
      curve: Motion.enter,
    );
  });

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
    _showPlaces();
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
    _released = false;
    _round++;
  });

  void _release(GatePass pass) {
    context.read<FrontDeskStore>().release(pass.id);
    setState(() => _released = true);
  }

  @override
  Widget build(BuildContext context) {
    final desk = context.watch<FrontDeskStore>();
    // A pass is for one day.
    context.select((SchoolClock c) => c.today);
    final checked = _passId == null ? null : desk.pass(_passId!);
    final expecting = widget.expecting == null
        ? null
        : desk.pass(widget.expecting!);
    final shown = checked ?? expecting;
    final ticket = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Shake(
          trigger: _refusals,
          child: PassTicket(
            pass: shown,
            stamp: checked == null ? null : passStamp(context, checked),
            stub: CodePlaces(_code, key: _places, waiting: checked == null),
          ),
        ),
        Unfold(
          open: checked?.state == PassState.used,
          onOpened: _showGone,
          child: checked?.state == PassState.used
              ? _Gone(checked!, key: _gone)
              : const SizedBox(width: double.infinity),
        ),
      ],
    );
    return widget.builder(context, ticket, _foot(checked));
  }

  Widget? _foot(GatePass? checked) {
    final gone = checked?.state == PassState.used;
    if (gone && !_released && widget.expecting != null) return null;
    // It can be cancelled while someone still looks for their card.
    final opens =
        checked != null &&
        context.read<FrontDeskStore>().verify(checked.code) != null;
    return Resize(
      alignment: Alignment.bottomCenter,
      child: Swap(
        value: (checked == null, opens, _round),
        alignment: Alignment.bottomCenter,
        child: checked == null
            ? _keys()
            : opens
            ? _slider(checked)
            : Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: 14,
                children: [
                  if (!gone)
                    Semantics(liveRegion: true, child: _Refusal(_reason())),
                  AppButton(
                    widget.expecting == null ? 'Check another pass' : 'Done',
                    wide: true,
                    kind: ButtonKind.soft,
                    onPressed: widget.expecting == null
                        ? _another
                        : () => Navigator.maybePop(context),
                  ),
                ],
              ),
      ),
    );
  }

  Widget _keys() {
    final height = MediaQuery.heightOf(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        // Room for two lines, so the keys stay put when a code is refused.
        Container(
          constraints: BoxConstraints(
            minHeight: MediaQuery.textScalerOf(context).scale(48),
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
        const SizedBox(height: 6),
        Keypad(
          onKey: _type,
          onBack: _delete,
          keyHeight: height < 640
              ? 44
              : height < 800
              ? 48
              : 54,
        ),
      ],
    );
  }

  /// The last look before someone leaves, right above the slider that lets them.
  Widget _slider(GatePass pass) {
    final student = context.read<DirectoryStore>().student(pass.studentId);
    final early = pass.pickupAt.difference(context.fmt.now).inMinutes;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Is this ${pass.pickupBy}?', style: context.type.heading),
        const SizedBox(height: 4),
        Text(
          early > 20
              ? 'They are ${Fmt.minutes(early)} early. Ask for something with '
                    'their name on it.'
              : 'Ask for something with their name on it.',
          style: context.type.body,
        ),
        const SizedBox(height: 14),
        SlideAction(
          'Let ${student.firstName} go',
          icon: Symbols.door_open_rounded,
          onDone: () => _release(pass),
        ),
        if (widget.expecting == null) ...[
          const SizedBox(height: 6),
          AppButton(
            'Not now',
            wide: true,
            kind: ButtonKind.plain,
            onPressed: _another,
          ),
        ],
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

/// What to say once they have left.
class _Gone extends StatelessWidget {
  const _Gone(this.pass, {super.key});

  final GatePass pass;

  @override
  Widget build(BuildContext context) {
    final name = context
        .read<DirectoryStore>()
        .student(pass.studentId)
        .firstName;
    return Padding(
      // The torn stub hangs lower than the ticket did.
      padding: const EdgeInsets.only(top: 42),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 4,
        children: [
          Text(
            '$name has left with ${pass.pickupBy}',
            style: context.type.heading,
          ),
          Text("$name's family has a notification.", style: context.type.body),
        ],
      ),
    );
  }
}
