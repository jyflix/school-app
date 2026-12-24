import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../app/contact.dart';
import '../../core/core.dart';
import '../../data/data.dart';
import 'applicants.dart';

/// Someone who has asked for a place. Push the card to the right to move them
/// on, or to the left to move them back; the buttons do the same.
class ApplicantCard extends StatefulWidget {
  const ApplicantCard(
    this.applicant, {
    super.key,
    required this.stage,
    required this.faceKey,
    required this.onMove,
    required this.onOpen,
    required this.onGone,
    this.leaving = false,
    this.arriving = false,
  });

  final Applicant applicant;

  /// The stop this card is shown at. The applicant may already have moved on.
  final AdmissionStage stage;

  /// Marks the picture, so that it can fly to the path.
  final GlobalKey faceKey;
  final ValueChanged<AdmissionStage> onMove;
  final VoidCallback onOpen;

  /// Called when a [leaving] card has closed up.
  final VoidCallback onGone;
  final bool leaving;

  /// Grows into the list, for someone who was just added or moved back.
  final bool arriving;

  @override
  State<ApplicantCard> createState() => _ApplicantCardState();
}

class _ApplicantCardState extends State<ApplicantCard>
    with TickerProviderStateMixin {
  /// How far the card has to be pushed before letting go moves someone.
  static const _reach = 92.0;

  /// 1 while the card is on the page, 0 once its place has closed up.
  late final _life = AnimationController(
    vsync: this,
    duration: Motion.slow,
    value: widget.arriving ? 0 : 1,
  );

  /// How far the card has been pushed, in pixels.
  late final _push = AnimationController.unbounded(vsync: this);
  bool _armed = false;

  AdmissionStage? get _target => switch (_push.value) {
    > 0 => widget.stage.next,
    < 0 => widget.stage.previous,
    _ => null,
  };

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (widget.arriving && _life.value == 0) {
      context.calm ? _life.value = 1 : _life.forward();
    }
  }

  @override
  void didUpdateWidget(ApplicantCard old) {
    super.didUpdateWidget(old);
    if (old.leaving == widget.leaving) return;
    if (widget.leaving) {
      _life.reverse().whenComplete(() {
        if (mounted && widget.leaving) widget.onGone();
      });
    } else {
      _push.value = 0;
      _life.forward();
    }
  }

  @override
  void dispose() {
    _life.dispose();
    _push.dispose();
    super.dispose();
  }

  void _drag(DragUpdateDetails d) {
    final to = _push.value + (d.primaryDelta ?? 0);
    final allowed = to > 0 ? widget.stage.next : widget.stage.previous;
    // With nowhere to go the card gives a little, then holds.
    _push.value = allowed == null ? to.clamp(-14.0, 14.0) : to;
    final armed = allowed != null && to.abs() >= _reach;
    if (armed != _armed) {
      if (armed) Haptic.tick(context);
      setState(() => _armed = armed);
    }
  }

  void _drop([DragEndDetails? _]) {
    final to = _target;
    final go = _armed && to != null;
    if (go) widget.onMove(to);
    // A class still has to be chosen, so the card waits at home for that.
    if (!go || to == AdmissionStage.enrolled) {
      _push.animateTo(
        0,
        duration: context.motion(Motion.slow),
        curve: Motion.pop,
      );
    }
    if (_armed) setState(() => _armed = false);
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: Listenable.merge([_life, _push]),
    child: _card(context),
    builder: (context, card) {
      final life = _life.value;
      final height = Motion.move.transform((life / .8).clamp(0, 1));
      return ClipRect(
        clipBehavior: life < 1 ? Clip.hardEdge : Clip.none,
        child: Align(
          alignment: Alignment.topCenter,
          heightFactor: height,
          child: Opacity(
            opacity: ((life - .4) / .6).clamp(0, 1),
            child: Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Stack(
                children: [
                  if (_push.value != 0 && !widget.leaving)
                    Positioned.fill(child: _way(context)),
                  Transform.translate(
                    offset: Offset(_push.value, 0),
                    child: card,
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    },
  );

  /// What shows behind the card as it is pushed: where it is going.
  Widget _way(BuildContext context) {
    final p = context.colors;
    final to = _target;
    if (to == null) return const SizedBox.shrink();
    final on = _push.value > 0;
    final ink = _armed ? p.onAccent : p.accent;
    final parts = [
      Icon(
        on ? Symbols.arrow_forward_rounded : Symbols.arrow_back_rounded,
        color: ink,
        size: 22,
      ),
      Text(
        to.label,
        style: context.type.label.copyWith(color: ink, fontSize: 15),
      ),
    ];
    return AnimatedContainer(
      duration: context.motion(Motion.quick),
      padding: const EdgeInsets.symmetric(horizontal: 14),
      alignment: on ? Alignment.centerLeft : Alignment.centerRight,
      decoration: BoxDecoration(
        color: _armed ? p.accent : p.wash,
        borderRadius: BorderRadius.circular(Corners.panel),
      ),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          spacing: 6,
          children: on ? parts : parts.reversed.toList(),
        ),
      ),
    );
  }

  Widget _card(BuildContext context) {
    final p = context.colors;
    final type = context.type;
    final a = widget.applicant;
    final next = widget.stage.next;
    final previous = widget.stage.previous;
    final student = studentOf(context.watch<DirectoryStore>(), a);
    final moves = !widget.leaving && next != null;
    return GestureDetector(
      onHorizontalDragUpdate: moves ? _drag : null,
      onHorizontalDragEnd: moves ? _drop : null,
      onHorizontalDragCancel: moves ? _drop : null,
      child: Panel(
        onTap: widget.onOpen,
        padding: const EdgeInsets.fromLTRB(16, 14, 10, 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Opacity(
                  key: widget.faceKey,
                  // The picture itself is on its way along the path.
                  opacity: widget.leaving ? 0 : 1,
                  child: Avatar(faceOf(a), size: 48),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(a.name, style: type.row),
                      Text(
                        [
                          student == null
                              ? 'Grade ${a.grade}'
                              : 'In ${student.classId}',
                          next == null
                              ? 'asked in ${context.fmt.month(a.enquiredOn)}'
                              : waiting(context, a).toLowerCase(),
                        ].join(', '),
                        style: type.small,
                      ),
                    ],
                  ),
                ),
                RoundButton(
                  icon: Symbols.call_rounded,
                  label: 'Call ${a.guardianName}',
                  color: p.accent,
                  iconSize: 23,
                  onTap: () => callNumber(context, a.phone),
                ),
              ],
            ),
            if (a.note.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 10, right: 6),
                child: Text(
                  a.note,
                  style: type.small.copyWith(color: p.ink),
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            if (next != null) ...[
              const SizedBox(height: 10),
              Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  if (previous != null)
                    AppButton(
                      'Move back',
                      kind: ButtonKind.plain,
                      icon: Symbols.arrow_back_rounded,
                      small: true,
                      onPressed: () => widget.onMove(previous),
                    )
                  else
                    const SizedBox.shrink(),
                  Padding(
                    padding: const EdgeInsets.only(right: 6, bottom: 4),
                    child: AppButton(
                      widget.stage.moveOn,
                      kind: ButtonKind.soft,
                      small: true,
                      onPressed: () => widget.onMove(next),
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}
