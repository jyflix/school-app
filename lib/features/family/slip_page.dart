import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../app/nav.dart';
import '../../core/core.dart';
import '../../data/data.dart';
import 'family_bits.dart';
import 'ink.dart';
import 'sign_here.dart';
import 'slip_answer.dart';
import 'slip_away.dart';
import 'slip_letter.dart';
import 'slip_words.dart';

/// One slip about one child: the letter to read and sign, or the answer given.
class SlipPage extends StatefulWidget {
  const SlipPage({super.key, required this.formId, required this.studentId});

  final String formId;
  final String studentId;

  @override
  State<SlipPage> createState() => _SlipPageState();
}

/// A letter that has just been signed and is on its way.
typedef _Sent = ({bool agreed, List<PenStroke> ink, Rect from, String child});

class _SlipPageState extends State<SlipPage>
    with SingleTickerProviderStateMixin {
  final _scroll = ScrollController();
  final _letter = GlobalKey();
  late String _studentId = widget.studentId;

  bool? _agree;
  List<PenStroke> _ink = const [];

  /// Answering again after having answered before.
  bool _changing = false;
  bool _tried = false;
  int _refused = 0;

  _Sent? _sent;
  bool _dropped = false;
  late final _away =
      AnimationController(vsync: this, duration: SlipAway.duration)
        ..addListener(_onAway)
        ..addStatusListener((s) {
          if (s.isCompleted) setState(() => _sent = null);
        });

  @override
  void dispose() {
    _away.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _onAway() {
    if (_dropped || _away.value < SlipAway.dropsAt) return;
    setState(() => _dropped = true);
  }

  void _start({String? studentId}) => setState(() {
    _studentId = studentId ?? _studentId;
    _agree = null;
    _ink = const [];
    _changing = false;
    _tried = false;
  });

  void _sign(ConsentForm form) {
    final agree = _agree;
    if (agree == null || !isSigned(context, _ink)) {
      Haptic.warn(context);
      return setState(() {
        _tried = true;
        _refused++;
      });
    }
    // Measured now, because signing changes what the page shows.
    final from = rectOf(_letter);
    final ink = _ink;
    context.read<FamilyStore>().sign(
      form.id,
      studentId: _studentId,
      signedBy: context.read<SessionStore>().me.id,
      agreed: agree,
      signature: signatureOf(ink),
    );
    final travels = !context.calm && from != null;
    setState(() {
      _sent = travels
          ? (agreed: agree, ink: ink, from: from, child: _studentId)
          : null;
      _dropped = !travels;
    });
    _start();
    if (!travels) {
      _scroll.jumpTo(0);
      return;
    }
    Haptic.tap(context);
    _away.forward(from: 0);
    _scroll.animateTo(0, duration: Motion.scene, curve: Motion.move);
  }

  @override
  Widget build(BuildContext context) {
    final family = context.watch<FamilyStore>();
    final directory = context.watch<DirectoryStore>();
    final me = context.watch<SessionStore>().me;
    final today = context.select((SchoolClock c) => c.today);
    final form = family.form(widget.formId);
    final child = directory.find(_studentId);
    if (form == null || child is! Student) {
      return const GonePage(
        Feature.consents,
        title: 'That slip is gone',
        message: 'Your other slips are under Permission slips.',
      );
    }
    final answer = form.answerFor(child.id);
    final closed = form.dueOn.isBefore(today);
    final asked = [
      for (final c in directory.childrenOf(me.id))
        if (form.classIds.contains(c.classId)) c,
    ];
    final inTheAir = _sent != null && !_dropped;

    final Widget body;
    if (inTheAir) {
      // Blank, so that nothing competes with the letter.
      body = SizedBox(height: MediaQuery.heightOf(context) * .7);
    } else if (answer != null && !_changing) {
      body = SlipAnswer(
        key: ValueKey((child.id, answer.signedAt)),
        form: form,
        child: child,
        answer: answer,
        onChange: closed ? null : () => setState(() => _changing = true),
      );
    } else if (closed) {
      body = SlipClosed(form: form, child: child);
    } else {
      body = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          KeyedSubtree(
            key: _letter,
            child: SlipLetter(
              form,
              student: child,
              foot: SignHere(
                agree: _agree,
                ink: _ink,
                tried: _tried,
                refused: _refused,
                last: _lastSignature(family, me.id),
                onAgree: (v) => setState(() => _agree = v),
                onInk: (v) => setState(() => _ink = v),
              ),
            ),
          ),
          const SizedBox(height: 18),
          AppButton(
            'Sign for ${child.firstName}',
            wide: true,
            icon: Symbols.draw_rounded,
            onPressed: () => _sign(form),
          ),
          if (_changing)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: AppButton(
                'Keep my answer',
                wide: true,
                kind: ButtonKind.plain,
                onPressed: _start,
              ),
            ),
        ],
      );
    }

    return Stack(
      children: [
        PageFrame(
          title: 'Permission slip',
          controller: _scroll,
          children: [
            if (asked.length > 1)
              Padding(
                padding: const EdgeInsets.only(bottom: 18),
                child: Choices(
                  wrap: true,
                  options: [for (final c in asked) (c.id, c.firstName)],
                  icons: {
                    for (final c in asked)
                      if (form.answerFor(c.id) != null)
                        c.id: Symbols.check_rounded,
                  },
                  value: child.id,
                  onChanged: (id) => _start(studentId: id),
                ),
              ),
            body,
          ],
        ),
        if (_sent case final sent?)
          Positioned.fill(
            child: SlipAway(
              animation: _away,
              from: sent.from,
              to: directory.nameOf(form.createdBy),
              letter: (dry) => MediaQuery(
                // The tick is drawn already.
                data: MediaQuery.of(context).copyWith(disableAnimations: true),
                child: SlipLetter(
                  form,
                  student: directory.student(sent.child),
                  foot: SignedFoot(
                    agreed: sent.agreed,
                    name: me.name,
                    on: context.fmt.now,
                    signature: Signature(sent.ink, dry: dry),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }

  /// How this parent signed last time, to use again.
  static List<PenStroke> _lastSignature(FamilyStore family, String me) {
    Consent? last;
    for (final f in family.forms) {
      for (final a in f.answers) {
        if (a.signedBy != me || a.signature.isEmpty) continue;
        if (last == null || a.signedAt.isAfter(last.signedAt)) last = a;
      }
    }
    return last == null ? const [] : strokesOf(last.signature);
  }
}
