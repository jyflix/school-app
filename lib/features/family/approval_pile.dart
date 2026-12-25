import 'dart:math' as math;

import 'package:flutter/physics.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/core.dart';
import '../../data/data.dart';
import 'decline_sheet.dart';
import 'leave_letter.dart';
import 'leave_words.dart';
import 'letter_out.dart';

/// Waiting requests as a small pile of letters. The top one is dragged right to
/// approve or left to decline; the buttons below do the same.
class ApprovalPile extends StatefulWidget {
  const ApprovalPile(this.waiting, {super.key});

  /// Top of the pile first.
  final List<LeaveRequest> waiting;

  @override
  State<ApprovalPile> createState() => _ApprovalPileState();
}

/// A letter that has been decided and is on its way out. It still says what it
/// said when the decision was made.
typedef _Gone = ({
  LeaveRequest request,
  List<LeaveEffect> effects,
  bool yes,
  double from,
  double height,
});

class _ApprovalPileState extends State<ApprovalPile>
    with TickerProviderStateMixin {
  final _pile = GlobalKey();

  /// How far the top letter has been pulled sideways.
  late final _x = AnimationController.unbounded(vsync: this);

  /// Runs once after every decision, while the letters below move up one place.
  /// Nothing can be decided until it is over, so that a second tap cannot
  /// answer a letter nobody has read. That holds without motion too.
  late final _rise = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 720),
    value: 1,
    animationBehavior: AnimationBehavior.preserve,
  );

  /// One small tug when the page opens, to show that the letter moves.
  late final _hint = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2300),
  );

  final _gone = <_Gone>[];
  bool _past = false;
  bool _busy = false;
  bool get _locked => _busy || _rise.isAnimating;
  bool _started = false;

  /// What saying yes would mean, for the letters in view.
  Map<String, List<LeaveEffect>> _effects = const {};

  /// The request that was answered last.
  String? _last;

  double _width = 320;
  double get _threshold => _width * .3;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (!context.calm) _hint.forward();
  }

  @override
  void dispose() {
    _x.dispose();
    _rise.dispose();
    _hint.dispose();
    super.dispose();
  }

  void _dragged(double by) {
    if (_locked) return;
    _hint.value = 1;
    _x.value += by;
    final past = _x.value.abs() > _threshold;
    if (past != _past) {
      _past = past;
      Haptic.tick(context);
    }
  }

  void _released(double velocity) {
    final x = _x.value;
    final flung =
        velocity.abs() > 700 && velocity.sign == x.sign && x.abs() > 40;
    _past = false;
    if (x.abs() <= _threshold && !flung) return _springBack(velocity);
    _decide(widget.waiting.first, yes: x > 0);
  }

  void _springBack([double velocity = 0]) {
    if (context.calm) {
      _x.value = 0;
      return;
    }
    _x.animateWith(
      SpringSimulation(
        const SpringDescription(mass: 1, stiffness: 260, damping: 22),
        _x.value,
        0,
        velocity,
      ),
    );
  }

  /// The buttons lean the letter over first, so they look like the drag.
  Future<void> _pressed({required bool yes}) async {
    if (_locked || widget.waiting.isEmpty) return;
    final request = widget.waiting.first;
    _busy = true;
    _hint.value = 1;
    if (!context.calm) {
      await _x.animateTo(
        _threshold * (yes ? 1.1 : -1.1),
        duration: Motion.base,
        curve: Motion.move,
      );
    }
    _busy = false;
    if (mounted) await _decide(request, yes: yes);
  }

  /// False once a request has been withdrawn, or passed on to someone else.
  bool _stillWaits(LeaveRequest request) =>
      widget.waiting.any((r) => r.id == request.id);

  Future<void> _decide(LeaveRequest request, {required bool yes}) async {
    if (_locked || !_stillWaits(request)) return _springBack();
    var reply = '';
    if (!yes) {
      _busy = true;
      final reason = await askWhyNot(context, request);
      _busy = false;
      if (!mounted) return;
      if (reason == null || !_stillWaits(request)) return _springBack();
      reply = reason;
    }
    final height = _pile.currentContext?.size?.height ?? 0;
    final from = _x.value;
    final leave = context.read<LeaveStore>();
    final travels = !context.calm;
    setState(() {
      _last = request.id;
      if (travels) {
        _gone.add((
          request: request,
          effects: _effects[request.id] ?? const [],
          yes: yes,
          from: from,
          height: height,
        ));
      }
    });
    _rise.forward(from: 0);
    if (!travels) Haptic.success(context);
    _x.value = 0;
    leave.decide(request.id, approve: yes, reply: reply);
  }

  /// Takes the last answer back. The letter returns by the way it went.
  void _undo(LeaveRequest last) {
    // The second half of a double tap.
    if (_last != last.id) return;
    setState(() {
      _last = null;
      _gone.removeWhere((g) => g.request.id == last.id);
    });
    context.read<LeaveStore>().reopen(last.id);
    // The next letter may be on its way out by now. That one goes first.
    if (context.calm || _busy) return;
    _x
      ..value = _width * (last.status == LeaveStatus.approved ? 1.2 : -1.2)
      ..animateTo(0, duration: Motion.slow, curve: Motion.enter);
  }

  @override
  Widget build(BuildContext context) {
    // Three show at most; more would only add edges.
    final shown = widget.waiting.take(3).toList();
    return LayoutBuilder(
      builder: (context, box) {
        _width = box.maxWidth;
        return _layout(context, shown);
      },
    );
  }

  Widget _layout(BuildContext context, List<LeaveRequest> shown) {
    final directory = context.watch<DirectoryStore>();
    final leave = context.watch<LeaveStore>();
    final last = leave.request(_last ?? '');
    final undoable = last != null && leave.canReopen(last) ? last : null;
    _effects = {
      for (final r in shown)
        if (directory.find(r.personId) case final person?)
          r.id: leaveEffects(context, person: person, from: r.from, to: r.to),
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Resize(
          duration: Motion.slow,
          clip: Clip.none,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              const SizedBox(width: double.infinity),
              if (shown.isNotEmpty)
                // Every sheet is as tall as the tallest, like real paper.
                IntrinsicHeight(
                  key: _pile,
                  child: AnimatedBuilder(
                    animation: Listenable.merge([_x, _rise, _hint]),
                    builder: (context, _) => Stack(
                      fit: StackFit.expand,
                      clipBehavior: Clip.none,
                      children: [
                        for (final (i, r) in shown.indexed.toList().reversed)
                          _sheet(i, r),
                      ],
                    ),
                  ),
                ),
              for (final g in _gone)
                Positioned(
                  key: ValueKey('gone-${g.request.id}'),
                  left: 0,
                  right: 0,
                  top: 0,
                  height: g.height == 0 ? null : g.height,
                  child: LeavingLetter(
                    g.request,
                    effects: g.effects,
                    yes: g.yes,
                    from: g.from,
                    onGone: () => setState(() => _gone.remove(g)),
                  ),
                ),
            ],
          ),
        ),
        if (shown.isNotEmpty) ...[
          const SizedBox(height: 30),
          _Buttons(
            onDecline: () => _pressed(yes: false),
            onApprove: () => _pressed(yes: true),
          ),
          const SizedBox(height: 4),
        ],
        if (shown.isNotEmpty || undoable != null)
          _Below(undoable, onUndo: _undo),
      ],
    );
  }

  Widget _sheet(int index, LeaveRequest request) {
    final rise = context.calm ? 1.0 : Motion.move.transform(_rise.value);
    final depth = index + 1 - rise;
    final top = index == 0;
    // Two quick tugs in the last part of the hint, after the page has settled.
    final h = ((_hint.value - .55) / .45).clamp(0.0, 1.0);
    final tug = math.sin(h * math.pi * 3) * 15 * (1 - h);
    final x = top ? _x.value + tug : 0.0;
    final pull = x / _width;
    final letter = Stack(
      fit: StackFit.passthrough,
      children: [
        LeaveLetter(request, effects: _effects[request.id] ?? const []),
        if (top && x.abs() > 16)
          Positioned.fill(
            child: LooseStamp(yes: x > 0, show: x.abs() / _threshold),
          ),
      ],
    );
    return KeyedSubtree(
      key: ValueKey(request.id),
      child: Opacity(
        opacity: (3 - depth).clamp(0, 1),
        child: Transform.translate(
          offset: Offset(x, depth * 5),
          child: Transform.rotate(
            angle: _lean(depth) + pull * .16,
            alignment: top ? const Alignment(0, 1.3) : Alignment.center,
            child: IgnorePointer(
              ignoring: !top,
              child: ExcludeSemantics(
                excluding: !top,
                child: GestureDetector(
                  onHorizontalDragUpdate: _busy
                      ? null
                      : (d) => _dragged(d.primaryDelta ?? 0),
                  onHorizontalDragEnd: _busy
                      ? null
                      : (d) => _released(d.primaryVelocity ?? 0),
                  onHorizontalDragCancel: _busy ? null : _springBack,
                  child: letter,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// Sheets lower in the pile lie a little crooked.
  static double _lean(double depth) {
    const at = [0.0, -.036, .04, -.012];
    final i = depth.floor().clamp(0, at.length - 2);
    return at[i] + (at[i + 1] - at[i]) * (depth - i).clamp(0, 1);
  }
}

class _Buttons extends StatelessWidget {
  const _Buttons({required this.onDecline, required this.onApprove});

  final VoidCallback onDecline;
  final VoidCallback onApprove;

  @override
  Widget build(BuildContext context) {
    final decline = AppButton(
      'Decline',
      wide: true,
      kind: ButtonKind.danger,
      icon: Symbols.close_rounded,
      onPressed: onDecline,
    );
    final approve = AppButton(
      'Approve',
      wide: true,
      icon: Symbols.check_rounded,
      onPressed: onApprove,
    );
    return context.largeText
        ? Column(children: [approve, const SizedBox(height: 10), decline])
        : Row(
            children: [
              Expanded(child: decline),
              const SizedBox(width: 12),
              Expanded(child: approve),
            ],
          );
  }
}

/// Says what became of the last letter, and lets it be taken back. It stays
/// here, for a message that floats would lie on the buttons for the next one.
class _Below extends StatelessWidget {
  const _Below(this.last, {required this.onUndo});

  /// Null until a letter is answered. Then it says how to drag one.
  final LeaveRequest? last;
  final ValueChanged<LeaveRequest> onUndo;

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    final caption = context.type.caption;
    final child = switch (last) {
      null => Text(
        'Or drag the letter: right to approve, left to decline.',
        textAlign: TextAlign.center,
        style: caption,
      ),
      final last => Wrap(
        alignment: WrapAlignment.center,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Text(
            '${last.status == LeaveStatus.approved ? 'Approved' : 'Declined'} '
            'for ${context.watch<DirectoryStore>().nameOf(last.personId)}.',
            textAlign: TextAlign.center,
            style: caption.copyWith(
              color: last.status == LeaveStatus.approved
                  ? p.goodText
                  : p.badText,
              fontWeight: FontWeight.w600,
            ),
          ),
          AppButton(
            'Undo',
            small: true,
            kind: ButtonKind.plain,
            onPressed: () => onUndo(last),
          ),
        ],
      ),
    };
    return Semantics(
      liveRegion: true,
      child: ConstrainedBox(
        // As tall as the button, so that nothing below it moves.
        constraints: const BoxConstraints(minHeight: 44),
        child: Swap(
          value: (last?.id, last?.status),
          alignment: Alignment.center,
          child: child,
        ),
      ),
    );
  }
}
