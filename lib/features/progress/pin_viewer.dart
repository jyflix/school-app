import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../app/nav.dart';
import '../../core/core.dart';
import '../../data/data.dart';
import 'badges.dart';
import 'pin.dart';

/// Ties a pin on the page to the same pin seen up close.
String pinTag(String badgeId) => 'pin-$badgeId';

/// Lifts a badge off the board to look at it up close.
Future<void> showPin(BuildContext context, Award award, Student student) {
  final calm = context.calm;
  return Navigator.of(context, rootNavigator: true).push<void>(
    PageRouteBuilder<void>(
      settings: const RouteSettings(name: 'badge'),
      transitionDuration: calm ? Motion.quick : Motion.slow,
      reverseTransitionDuration: calm ? Motion.quick : Motion.base,
      opaque: false,
      pageBuilder: (_, _, _) => AnnotatedRegion(
        // The hill is a deep colour in both looks.
        value: overlayFor(Brightness.dark),
        child: HeroMode(
          enabled: !calm,
          child: PinViewer(
            award,
            student: student,
            mine: context.read<SessionStore>().me.id == student.id,
          ),
        ),
      ),
      // The colour covers the page before any words arrive, so the two are
      // never read through each other.
      transitionsBuilder: (context, animation, _, child) => Stack(
        fit: StackFit.expand,
        children: [
          FadeTransition(
            opacity: CurvedAnimation(
              parent: animation,
              curve: const Interval(0, .55, curve: Curves.easeOut),
            ),
            child: ColoredBox(color: context.colors.hill),
          ),
          FadeTransition(
            opacity: CurvedAnimation(
              parent: animation,
              curve: const Interval(.5, 1),
            ),
            child: child,
          ),
        ],
      ),
    ),
  );
}

/// One badge, large enough to turn over in your hand.
class PinViewer extends StatefulWidget {
  const PinViewer(
    this.award, {
    super.key,
    required this.student,
    required this.mine,
  });

  final Award award;
  final Student student;

  /// Whether the badge belongs to the person looking.
  final bool mine;

  @override
  State<PinViewer> createState() => _PinViewerState();
}

class _PinViewerState extends State<PinViewer> with TickerProviderStateMixin {
  late final _tilt = Tilt(this);
  late final _light = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1500),
  );
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (context.calm) {
      _light.value = 1;
    } else {
      // It swings a little as it is picked up, which also shows it can move.
      _light.forward();
      _tilt.nudge(const Offset(9, -4));
    }
  }

  @override
  void dispose() {
    _tilt.dispose();
    _light.dispose();
    super.dispose();
  }

  Offset _lean = Offset.zero;

  void _drag(DragUpdateDetails d) {
    _lean += d.delta / 130;
    _lean = Offset(_lean.dx.clamp(-1, 1), _lean.dy.clamp(-1, 1));
    _tilt.lean(_lean, still: context.calm);
  }

  void _letGo() {
    _lean = Offset.zero;
    _tilt.lean(Offset.zero, still: context.calm);
  }

  @override
  Widget build(BuildContext context) {
    final a = widget.award;
    final type = context.type;
    final p = context.colors;
    final screen = MediaQuery.sizeOf(context);
    final size = math.min(screen.width * .68, screen.height * .36).toDouble();
    final soft = type.body.copyWith(color: Colors.white);
    final next = widget.mine && !a.earned ? _next(a) : null;
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: SafeArea(
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onPanStart: a.earned ? (_) => Haptic.tick(context) : null,
          onPanUpdate: a.earned ? _drag : null,
          onPanEnd: a.earned ? (_) => _letGo() : null,
          onPanCancel: a.earned ? _letGo : null,
          child: Stack(
            children: [
              Center(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(28, 64, 28, 28),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 420),
                    child: Column(
                      children: [
                        Hero(
                          tag: pinTag(a.id),
                          child: Pin(
                            a.id,
                            size: size,
                            progress: a.earned ? 1 : math.min(a.progress, .99),
                            tilt: _tilt,
                            sweep: _light,
                            onFelt: true,
                          ),
                        ),
                        const SizedBox(height: 30),
                        Text(
                          a.name,
                          textAlign: TextAlign.center,
                          style: type.display.copyWith(color: Colors.white),
                        ),
                        const SizedBox(height: 8),
                        Text(a.how, textAlign: TextAlign.center, style: soft),
                        const SizedBox(height: 14),
                        Text(
                          a.earned
                              ? widget.mine
                                    ? 'You earned this one.'
                                    : '${widget.student.firstName} earned '
                                          'this one.'
                              : _toGo(a),
                          textAlign: TextAlign.center,
                          style: type.row.copyWith(color: Colors.white),
                        ),
                        if (a.earned) ...[
                          const SizedBox(height: 26),
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Symbols.swipe_rounded,
                                size: 20,
                                color: Colors.white.withValues(alpha: .86),
                              ),
                              const SizedBox(width: 8),
                              Flexible(
                                child: Text(
                                  'Drag to tilt it',
                                  style: type.small.copyWith(
                                    color: Colors.white.withValues(alpha: .86),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                        if (next case (final feature, final label)) ...[
                          const SizedBox(height: 28),
                          _GoButton(
                            label,
                            onTap: () {
                              Navigator.pop(context);
                              context.open(feature);
                            },
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
              PositionedDirectional(
                top: 6,
                end: 12,
                child: RoundButton(
                  icon: Symbols.close_rounded,
                  label: 'Close',
                  color: Colors.white,
                  background: p.hillShade,
                  onTap: () => Navigator.pop(context),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Progress, and what is left, as one line.
  static String _toGo(Award a) {
    if (a.goal == 1 || a.id == 'highnoon') return progressWords(a);
    final left = a.goal - a.current;
    return '${progressWords(a)}, '
        '${a.id == 'focus' ? Fmt.minutes(left) : left} to go';
  }

  /// Where to go to get closer to a badge, when the app has such a place.
  static (Feature, String)? _next(Award a) => switch (a.id) {
    'steady' || 'fullmarks' => (Feature.homework, 'Open homework'),
    'quiz' || 'perfect' => (Feature.quizzes, 'Take a quiz'),
    'focus' => (Feature.focus, 'Start a focus session'),
    'reader' => (Feature.library, 'Find a book'),
    'club' => (Feature.clubs, 'See the clubs'),
    'curious' => (Feature.questions, 'Ask a question'),
    'highnoon' => (Feature.exams, 'See the exam dates'),
    _ => null,
  };
}

/// A button that stands out on the coloured background.
class _GoButton extends StatelessWidget {
  const _GoButton(this.label, {required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Pressable(
    onTap: onTap,
    child: Container(
      constraints: const BoxConstraints(minHeight: 50),
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 13),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(Corners.tile),
      ),
      child: Text(
        label,
        textAlign: TextAlign.center,
        style: context.type.label.copyWith(color: const Color(0xFF14171F)),
      ),
    ),
  );
}
