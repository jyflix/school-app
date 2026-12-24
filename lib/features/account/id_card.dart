import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../app/people.dart';
import '../../core/core.dart';
import '../../data/data.dart';

/// A school ID you can tilt with a finger and turn over with a tap.
class IdCardPage extends StatefulWidget {
  const IdCardPage({super.key});

  @override
  State<IdCardPage> createState() => _IdCardPageState();
}

class _IdCardPageState extends State<IdCardPage>
    with SingleTickerProviderStateMixin {
  bool _back = false;

  /// How far it leans, in radians. On its own, so that only the card is drawn
  /// again as it moves.
  final _tilt = ValueNotifier(Offset.zero);
  Offset _from = Offset.zero;

  late final AnimationController _settle = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 700),
  )..addListener(_ease);

  void _ease() =>
      _tilt.value = _from * (1 - Curves.elasticOut.transform(_settle.value));

  @override
  void dispose() {
    _settle.dispose();
    _tilt.dispose();
    super.dispose();
  }

  void _drop() {
    if (context.calm) {
      _tilt.value = Offset.zero;
      return;
    }
    _from = _tilt.value;
    _settle.forward(from: 0);
  }

  void _lean(DragUpdateDetails d) => _tilt.value = Offset(
    (_tilt.value.dx + d.delta.dx / 260).clamp(-.42, .42),
    (_tilt.value.dy + d.delta.dy / 260).clamp(-.42, .42),
  );

  @override
  Widget build(BuildContext context) {
    final me = context.watch<SessionStore>().me;
    return PageFrame(
      title: 'ID card',
      subtitle: 'Tap to turn it over. Show the code at the gate or library.',
      children: [
        const SizedBox(height: 8),
        Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 340),
            child: Semantics(
              button: true,
              label: _back ? 'Show the front' : 'Show the code on the back',
              child: GestureDetector(
                onTap: () {
                  Haptic.tap(context);
                  setState(() => _back = !_back);
                },
                onPanStart: (_) => _settle.stop(),
                onPanUpdate: _lean,
                onPanEnd: (_) => _drop(),
                onPanCancel: _drop,
                child: ValueListenableBuilder(
                  valueListenable: _tilt,
                  builder: (context, tilt, card) =>
                      Turn(x: -tilt.dy, y: tilt.dx, child: card),
                  child: Reveal(
                    from: const Offset(0, 60),
                    duration: Motion.scene,
                    child: Flip(
                      flipped: _back,
                      front: _Face(me, tilt: _tilt),
                      back: _Reverse(me),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 26),
        AppButton(
          _back ? 'Show the front' : 'Show the code',
          kind: ButtonKind.soft,
          wide: true,
          icon: _back ? Symbols.badge_rounded : Symbols.qr_code_rounded,
          onPressed: () => setState(() => _back = !_back),
        ),
      ],
    );
  }
}

const _cardRatio = 1.5;

class _Face extends StatelessWidget {
  const _Face(this.person, {required this.tilt});

  final Person person;
  final ValueNotifier<Offset> tilt;

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    final type = context.type;
    final directory = context.read<DirectoryStore>();
    final school = directory.info;
    return AspectRatio(
      aspectRatio: 1 / _cardRatio,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(24),
        child: LayoutBuilder(
          builder: (context, box) {
            final w = box.maxWidth, h = box.maxHeight;
            return MediaQuery.withClampedTextScaling(
              maxScaleFactor: 1.15,
              child: Stack(
                children: [
                  Positioned.fill(
                    child: ValueListenableBuilder(
                      valueListenable: tilt,
                      builder: (context, tilt, _) {
                        // The sun shifts as the card tilts, as if printed on
                        // foil.
                        final t = (.5 + tilt.dx * .9).clamp(.02, .98);
                        return CustomPaint(
                          painter: SkyPainter(
                            t: t,
                            arc: SunArc(
                              width: w,
                              top: h * .13,
                              horizon: h * .4,
                              inset: 40,
                            ),
                            hill: p.hill,
                            hillShade: p.hillShade,
                            dark: p.isDark,
                            sunRadius: 19,
                            showClouds: false,
                          ),
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(20, 18, 20, 0),
                            child: Text(
                              school.name,
                              style: type.heading.copyWith(
                                color: SkyColors.at(t, dark: p.isDark).ink,
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                  Positioned(
                    left: 20,
                    top: h * .4 + 26,
                    child: Container(
                      padding: const EdgeInsets.all(4),
                      decoration: const BoxDecoration(
                        color: Colors.white,
                        shape: BoxShape.circle,
                      ),
                      child: Avatar(person, size: 76),
                    ),
                  ),
                  Positioned(
                    left: 20,
                    right: 20,
                    bottom: 20,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            person.name,
                            style: type.display.copyWith(color: Colors.white),
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          describe(context, person),
                          style: type.body.copyWith(color: Colors.white),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 16),
                        Row(
                          children: [
                            for (final (label, value) in _facts(directory))
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      label,
                                      style: type.caption.copyWith(
                                        color: Colors.white,
                                      ),
                                    ),
                                    Text(
                                      value,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: type.number.copyWith(
                                        color: Colors.white,
                                        fontSize: 17,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  List<(String, String)> _facts(DirectoryStore directory) => switch (person) {
    Student s => [
      ('Roll', '${s.roll}'),
      ('House', s.house.label),
      ('Blood', s.bloodGroup),
    ],
    Guardian g => [('Children', '${g.childIds.length}'), ('Pick-up', 'Yes')],
    Staff s => [('Staff since', '${s.joined.year}'), ('ID', _number(s.id))],
  };
}

String _number(String id) {
  // A short, stable card number.
  var n = 7;
  for (final c in id.codeUnits) {
    n = (n * 31 + c) % 899999;
  }
  return '${100000 + n}';
}

class _Reverse extends StatelessWidget {
  const _Reverse(this.person);

  final Person person;

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    final type = context.type;
    final school = context.read<DirectoryStore>().info;
    return AspectRatio(
      aspectRatio: 1 / _cardRatio,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: p.hill,
          borderRadius: BorderRadius.circular(24),
        ),
        child: MediaQuery.withClampedTextScaling(
          maxScaleFactor: 1.15,
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: LayoutBuilder(
              builder: (context, box) => Column(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  CodeView.qr(
                    'SUNDIAL:${person.id}',
                    size: math.min(box.maxWidth, box.maxHeight * .56),
                    label: 'Your ID as a QR code',
                  ),
                  CodeView.bars(
                    _number(person.id),
                    width: math.min(220, box.maxWidth),
                    height: 60,
                  ),
                  Text(
                    'If found, please call ${school.phone}\nor hand in to '
                    '${school.name}.',
                    textAlign: TextAlign.center,
                    style: type.small.copyWith(color: Colors.white),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
