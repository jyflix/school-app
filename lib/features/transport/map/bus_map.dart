import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../core/core.dart';
import '../../../data/data.dart';
import 'bus_tracker.dart';
import 'buses_painter.dart';
import 'map_ink.dart';
import 'map_layout.dart';
import 'map_names.dart';
import 'town_painter.dart';

/// A bus to show on a [BusMap].
class MapBus {
  const MapBus({required this.trip, required this.motion, this.color});

  final Trip trip;
  final BusMotion motion;

  /// Gives the route a colour of its own, for maps with several.
  final Color? color;

  bool get live => trip.state == TripState.running;
}

/// Lets a page find the bus on its map, and make it bob when someone climbs on.
class BusMapHandle {
  _BusMapState? _map;

  /// Where the bus is on the screen. Null when no map is showing.
  Rect? get busRect => _map?._busRect();

  void bob() => _map?._bobOnce();
}

/// The town from above with one or more buses in it.
///
/// With one bus it names every stop, fills in the road already driven, and frames
/// the whole route, or keeps up with the bus when [follow] is on. With several it
/// shows each route in its own colour and names the routes.
class BusMap extends StatefulWidget {
  const BusMap({
    super.key,
    required this.buses,
    this.follow = false,
    this.homes = const {},
    this.handle,
    this.insets = EdgeInsets.zero,
    this.corner = Size.zero,
    this.radius = Corners.panel,
    this.caption = true,
    required this.label,
  });

  final List<MapBus> buses;
  final bool follow;

  /// Whose stop is whose: a stop's id, and the person to show on its flag.
  final Map<String, Person> homes;
  final BusMapHandle? handle;

  /// Parts of the map covered by something else, such as the status bar.
  final EdgeInsets insets;

  /// The top right corner, when a button sits there. Names keep out of it.
  final Size corner;
  final double radius;

  /// Says underneath that the position is simulated. On the map it would sooner
  /// or later cover a stop. Turn it off to place [Simulated] somewhere else.
  final bool caption;

  /// What screen readers say in place of the picture.
  final String label;

  @override
  State<BusMap> createState() => _BusMapState();
}

class _BusMapState extends State<BusMap> with TickerProviderStateMixin {
  late final _bob = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 620),
    value: 1,
  );

  /// Runs when the camera goes from the whole route to following the bus, or
  /// back.
  late final _zoom = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1100),
    value: 1,
  );
  late final _named = CurvedAnimation(
    parent: _zoom,
    curve: const Interval(.55, 1),
  );
  ({double scale, Offset focus})? _from;

  /// How far the camera looks up the road: fully while the bus drives, not at all
  /// while it stands at a stop.
  late final _lead = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1400),
    value: _moving ? 1 : 0,
  );

  bool get _moving {
    final first = widget.buses.first;
    return first.live && first.trip.moving;
  }

  MapLayout? _layout;
  int? _layoutKey;
  var _drawn = <DrawnBus>[];
  Size _size = Size.zero;

  @override
  void initState() {
    super.initState();
    widget.handle?._map = this;
  }

  @override
  void didUpdateWidget(BusMap old) {
    super.didUpdateWidget(old);
    if (old.handle != widget.handle) {
      if (old.handle?._map == this) old.handle?._map = null;
      widget.handle?._map = this;
    }
    if (old.follow != widget.follow && _layout != null) {
      _from = _camera(_layout!, old.follow);
      context.calm ? _zoom.value = 1 : _zoom.forward(from: 0);
    }
    if (context.calm) {
      _lead.value = _moving ? 1 : 0;
    } else {
      _moving ? _lead.forward() : _lead.reverse();
    }
  }

  @override
  void dispose() {
    if (widget.handle?._map == this) widget.handle?._map = null;
    _named.dispose();
    _bob.dispose();
    _lead.dispose();
    _zoom.dispose();
    _layout?.dispose();
    super.dispose();
  }

  void _bobOnce() {
    if (!context.calm) _bob.forward(from: 0);
  }

  // Camera --------------------------------------------------------------------

  /// The scale the map is shown at now, and the place in the town at its centre.
  ({double scale, Offset focus}) _camera(MapLayout layout, bool follow) {
    final to = (
      scale: layout.zoom.scale,
      focus: follow ? _ahead() : layout.focus,
    );
    final from = _from;
    if (from == null || _zoom.value == 1) return to;
    final t = Motion.move.transform(_zoom.value);
    return (
      scale: from.scale * math.pow(to.scale / from.scale, t),
      focus: Offset.lerp(from.focus, to.focus, t)!,
    );
  }

  /// A little up the road from the bus, so there is more to see of where it is
  /// going than of where it has been.
  Offset _ahead() {
    final bus = _drawn.first;
    final here = bus.shape.at(bus.distance);
    final there = bus.shape.at(math.min(bus.shape.length, bus.distance + 150));
    return Offset.lerp(here, there, .45 * Motion.move.transform(_lead.value))!;
  }

  Matrix4 _transform(MapLayout layout) {
    final (:scale, :focus) = _camera(layout, widget.follow);
    final k = scale / layout.zoom.scale;
    final at = layout.zoom.place(focus) * k;
    final centre = widget.insets.deflateRect(Offset.zero & _size).center;
    return Matrix4.translationValues(centre.dx - at.dx, centre.dy - at.dy, 0)
      ..scaleByDouble(k, k, 1, 1);
  }

  Rect? _busRect() {
    final layout = _layout;
    final box = context.findRenderObject();
    if (layout == null || box is! RenderBox || !box.attached) return null;
    final bus = _drawn.first;
    final at = MatrixUtils.transformPoint(
      _transform(layout),
      layout.zoom.place(bus.shape.at(bus.distance)),
    );
    return Rect.fromCenter(
      center: box.localToGlobal(at),
      width: layout.zoom.bus * .5,
      height: layout.zoom.bus * .5,
    );
  }

  // Layout --------------------------------------------------------------------

  /// The zoom and the names, kept until something that matters to them changes.
  MapLayout _arrange(BuildContext context, Size size) {
    final scaler = MediaQuery.textScalerOf(context)
        .clamp(maxScaleFactor: MapLayout.maxText);
    final key = Object.hashAll([
      size,
      context.colors,
      scaler,
      widget.follow,
      if (!widget.follow) ...[widget.insets, widget.corner],
      for (final b in widget.buses) ...[b.trip.routeId, b.trip.run],
      for (final h in widget.homes.entries) ...[h.key, h.value.id],
    ]);
    if (key != _layoutKey) {
      _layoutKey = key;
      _layout?.dispose();
      _layout = MapLayout.of(
        context,
        size: size,
        insets: widget.insets,
        trips: [for (final b in widget.buses) b.trip],
        follow: widget.follow,
        homes: widget.homes,
        corner: widget.corner,
        scaler: scaler,
      );
    }
    final layout = _layout!;
    _drawn = [
      for (final (i, b) in widget.buses.indexed)
        DrawnBus(
          shape: layout.shapes[i],
          motion: b.motion,
          live: b.live,
          moving: b.live && b.trip.moving,
          color: b.color,
          next: b.live ? b.trip.stopIndex : null,
          homeward: b.trip.run == TripRun.afternoon,
          schoolGap: layout.schoolGap,
        ),
    ];
    return layout;
  }

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    final land = MapInk.of(p).land;
    return Semantics(
      container: true,
      image: true,
      label: widget.label,
      child: ExcludeSemantics(
        child: _Captioned(
          show: widget.caption,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(widget.radius),
            child: ColoredBox(
              color: land,
              child: LayoutBuilder(
                builder: (context, box) {
                  _size = box.biggest;
                  final layout = _arrange(context, _size);
                  final layer = layout.zoom.layer;
                  return Stack(
                    children: [
                      Positioned(
                        left: 0,
                        top: 0,
                        width: layer.width,
                        height: layer.height,
                        child: AnimatedBuilder(
                          animation: Listenable.merge([
                            _zoom,
                            _lead,
                            if (widget.follow) widget.buses.first.motion,
                          ]),
                          builder: (context, child) => Transform(
                            transform: _transform(layout),
                            child: child,
                          ),
                          child: _layers(layout, p),
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// Three sheets, so that only the one with the buses is ever painted again.
  Widget _layers(MapLayout layout, Palette p) => Stack(
    children: [
      Positioned.fill(
        child: RepaintBoundary(
          child: CustomPaint(
            painter: TownPainter(
              town: layout.town,
              zoom: layout.zoom,
              palette: p,
              reach: layout.reach,
              roads: [
                for (final (i, b) in widget.buses.indexed)
                  (shape: layout.shapes[i], color: _quiet(p, b.color)),
              ],
            ),
          ),
        ),
      ),
      Positioned.fill(
        child: RepaintBoundary(
          child: FadeTransition(
            opacity: _named,
            child: Stack(
              children: [
                Positioned.fill(
                  child: CustomPaint(
                    painter: NamesPainter(
                      names: layout.names,
                      places: layout.places,
                      markers: layout.markers,
                      palette: p,
                    ),
                  ),
                ),
                for (final (i, n) in layout.names.indexed)
                  if (n.person case final person?)
                    Positioned.fromRect(
                      rect: MapName.pictureIn(layout.places[i].box),
                      child: Avatar(person, size: MapName.picture),
                    ),
              ],
            ),
          ),
        ),
      ),
      Positioned.fill(
        child: RepaintBoundary(
          child: CustomPaint(
            painter: BusesPainter(
              buses: _drawn,
              zoom: layout.zoom,
              palette: p,
              school: layout.town.school,
              bob: _bob,
              smallStops: widget.buses.length > 1,
            ),
          ),
        ),
      ),
    ],
  );

  /// A route's own colour, toned down for road it has not driven yet.
  Color? _quiet(Palette p, Color? color) => color == null
      ? null
      : Color.lerp(MapInk.of(p).land, color, p.isDark ? .5 : .42);
}

/// A map with [Simulated] under it, in the height the map was given.
class _Captioned extends StatelessWidget {
  const _Captioned({required this.show, required this.child});

  final bool show;
  final Widget child;

  @override
  Widget build(BuildContext context) => show
      ? Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(child: child),
            const SizedBox(height: 4),
            const Align(
              alignment: AlignmentDirectional.centerStart,
              child: Simulated(),
            ),
          ],
        )
      : child;
}
