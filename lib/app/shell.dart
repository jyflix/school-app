import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/core.dart';
import '../data/data.dart';
import 'nav.dart';
import 'sun_bar.dart';

/// The signed-in app: this role's five tabs.
///
/// Tabs are built the first time they are visited, then kept, so scroll
/// positions and half-typed searches survive a trip to another tab.
class RoleShell extends StatefulWidget {
  const RoleShell({super.key});

  @override
  State<RoleShell> createState() => _RoleShellState();
}

class _RoleShellState extends State<RoleShell> {
  late final CurrentTab _tab = context.read<CurrentTab>();
  late final List<Feature> _tabs = Feature.tabsFor(
    context.read<SessionStore>().role,
  );
  final _open = <Feature, ({Widget page, ScrollController scroll})>{};
  Feature? _previous;

  @override
  void initState() {
    super.initState();
    if (!_tabs.contains(_tab.value)) _tab.value = Feature.today;
    _tab.addListener(_changed);
  }

  @override
  void dispose() {
    _tab.removeListener(_changed);
    for (final t in _open.values) {
      t.scroll.dispose();
    }
    super.dispose();
  }

  void _changed() => setState(() {});

  void _select(Feature tab) {
    if (tab != _tab.value) {
      Haptic.tick(context);
      _previous = _tab.value;
      _tab.value = tab;
      return;
    }
    // Tapping the current tab again goes back to the top of it.
    final scroll = _open[tab]?.scroll;
    if (scroll == null || !scroll.hasClients) return;
    scroll.animateTo(
      0,
      duration: context.motion(Motion.slow) + const Duration(milliseconds: 1),
      curve: Motion.move,
    );
  }

  @override
  Widget build(BuildContext context) {
    final current = _tab.value;
    _open.putIfAbsent(
      current,
      () => (
        page: context.read<Pages>().build(current),
        scroll: ScrollController(),
      ),
    );
    final me = context.watch<SessionStore>().me;
    final toMark = me.role == Role.teacher
        ? context.watch<HomeworkStore>().toMark(me.id).length
        : 0;
    return PopScope(
      canPop: current == Feature.today,
      onPopInvokedWithResult: (popped, _) {
        if (!popped) _select(Feature.today);
      },
      child: Scaffold(
        body: Stack(
          children: [
            for (final tab in _tabs)
              if (_open[tab] case final open?)
                Positioned.fill(
                  key: ValueKey(tab),
                  child: _Pane(
                    active: tab == current,
                    from: _previous == null
                        ? 0
                        : (_tabs.indexOf(tab) - _tabs.indexOf(_previous!)).sign
                              .toDouble(),
                    child: PrimaryScrollController(
                      controller: open.scroll,
                      child: open.page,
                    ),
                  ),
                ),
          ],
        ),
        bottomNavigationBar: SunBar(
          tabs: _tabs,
          current: current,
          onTap: _select,
          badges: {
            Feature.chat: context.watch<ChatStore>().unread(me.id),
            Feature.marking: toMark,
          },
        ),
      ),
    );
  }
}

/// One tab's page. It slides in when chosen and sleeps when hidden.
class _Pane extends StatefulWidget {
  const _Pane({required this.active, required this.from, required this.child});

  final bool active;

  /// Which side it comes in from, -1 or 1.
  final double from;
  final Widget child;

  @override
  State<_Pane> createState() => _PaneState();
}

class _PaneState extends State<_Pane> with SingleTickerProviderStateMixin {
  late final _enter = AnimationController(
    vsync: this,
    duration: Motion.base,
    value: widget.from == 0 ? 1 : 0,
  );
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (widget.active) _play();
  }

  @override
  void didUpdateWidget(_Pane old) {
    super.didUpdateWidget(old);
    if (widget.active && !old.active) _play();
  }

  void _play() => context.calm ? _enter.value = 1 : _enter.forward(from: 0);

  @override
  void dispose() {
    _enter.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Offstage(
    offstage: !widget.active,
    child: TickerMode(
      enabled: widget.active,
      child: HeroMode(
        enabled: widget.active,
        child: ExcludeFocus(
          excluding: !widget.active,
          child: AnimatedBuilder(
            animation: _enter,
            builder: (context, child) {
              final t = Motion.enter.transform(_enter.value);
              return Opacity(
                // Not from nothing, or the page would flash blank.
                opacity: .4 + .6 * t,
                child: Transform.translate(
                  offset: Offset((1 - t) * 26 * widget.from, 0),
                  child: child,
                ),
              );
            },
            child: widget.child,
          ),
        ),
      ),
    ),
  );
}
