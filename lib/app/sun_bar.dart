import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../core/core.dart';
import 'feature.dart';

/// The tab bar. A small sun sits behind the current tab and hops over to the
/// next one.
class SunBar extends StatefulWidget {
  const SunBar({
    super.key,
    required this.tabs,
    required this.current,
    required this.onTap,
    this.badges = const {},
  });

  final List<Feature> tabs;
  final Feature current;
  final ValueChanged<Feature> onTap;

  /// How many things are waiting in a tab.
  final Map<Feature, int> badges;

  @override
  State<SunBar> createState() => _SunBarState();
}

class _SunBarState extends State<SunBar> with SingleTickerProviderStateMixin {
  late final _hop = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 540),
    value: 1,
  );
  late double _from = _index;
  late double _to = _index;

  double get _index => widget.tabs.indexOf(widget.current).toDouble();
  double get _at =>
      _from + (_to - _from) * Curves.easeInOutCubic.transform(_hop.value);

  @override
  void didUpdateWidget(SunBar old) {
    super.didUpdateWidget(old);
    if (_index == _to) return;
    _from = _at;
    _to = _index;
    context.calm ? _hop.value = 1 : _hop.forward(from: 0);
  }

  @override
  void dispose() {
    _hop.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    final scaler = MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.3);
    final text = context.type.caption.copyWith(
      fontSize: 12.5,
      height: 1.2,
      fontWeight: FontWeight.w600,
    );
    final height = 50 + scaler.scale(12.5) * 1.2 + 8;
    return Container(
      decoration: BoxDecoration(
        color: p.canvas,
        border: Border(top: BorderSide(color: p.line)),
      ),
      padding: EdgeInsets.only(bottom: MediaQuery.paddingOf(context).bottom),
      child: Center(
        heightFactor: 1,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: Layout.maxWidth),
          child: SizedBox(
            height: height,
            child: CustomPaint(
              painter: _SunPainter(
                hop: _hop,
                position: () => _at,
                distance: () => (_to - _from).abs(),
                count: widget.tabs.length,
                color: p.sun,
                direction: Directionality.of(context),
              ),
              child: Row(
                children: [
                  for (final tab in widget.tabs)
                    Expanded(child: _tab(context, tab, text, scaler)),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _tab(
    BuildContext context,
    Feature tab,
    TextStyle style,
    TextScaler scaler,
  ) {
    final p = context.colors;
    final on = tab == widget.current;
    final waiting = widget.badges[tab] ?? 0;
    return Pressable(
      onTap: () => widget.onTap(tab),
      selected: on,
      label: waiting > 0 ? '${tab.title}, $waiting waiting' : tab.title,
      excludeChildSemantics: true,
      dip: .92,
      child: Padding(
        padding: const EdgeInsets.only(top: 4),
        child: Column(
          children: [
            SizedBox(
              width: 56,
              height: 44,
              child: Stack(
                clipBehavior: Clip.none,
                alignment: Alignment.center,
                children: [
                  FillIcon(
                    tab.icon,
                    fill: on ? 1 : 0,
                    size: 25,
                    color: on ? p.onSun : p.inkSoft,
                  ),
                  if (waiting > 0)
                    PositionedDirectional(
                      top: 1,
                      end: 3,
                      child: CountDot(waiting),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 1),
            Text(
              tab.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textScaler: scaler,
              style: style.copyWith(color: on ? p.ink : p.inkSoft),
            ),
          ],
        ),
      ),
    );
  }
}

class _SunPainter extends CustomPainter {
  _SunPainter({
    required this.hop,
    required this.position,
    required this.distance,
    required this.count,
    required this.color,
    required this.direction,
  }) : super(repaint: hop);

  final Animation<double> hop;
  final double Function() position;
  final double Function() distance;
  final int count;
  final Color color;
  final TextDirection direction;

  @override
  void paint(Canvas canvas, Size size) {
    final t = hop.value;
    final slot = size.width / count;
    var x = (position() + .5) * slot;
    if (direction == TextDirection.rtl) x = size.width - x;
    final lift = math.sin(math.pi * t) * (20 + 9 * math.min(3, distance()));
    // It squashes a little as it lands.
    final land = t < .84 ? 0.0 : math.sin((t - .84) / .16 * math.pi);
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(x, 26 - lift + land * 2.5),
        width: 44 * (1 + land * .13),
        height: 44 * (1 - land * .13),
      ),
      Paint()..color = color,
    );
  }

  @override
  bool shouldRepaint(_SunPainter old) =>
      old.color != color || old.count != count || old.position() != position();
}
