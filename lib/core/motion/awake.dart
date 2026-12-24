import 'dart:async';

import 'package:flutter/widgets.dart';

/// Lets background movement rest while nobody is using the phone.
///
/// Drifting clouds and the beating sun dot look alive, but redrawing them all
/// day would drain the battery. Half a minute after the last touch they come to
/// rest, and the next touch sets them going again.
class Awake extends StatefulWidget {
  const Awake({super.key, required this.child});

  final Widget child;

  static const rest = Duration(seconds: 30);

  /// Whether background movement should run. Rebuilds when that changes.
  static bool of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_AwakeScope>()?.awake ?? true;

  @override
  State<Awake> createState() => _AwakeState();
}

class _AwakeState extends State<Awake> {
  late final AppLifecycleListener _life;
  Timer? _timer;
  bool _awake = true;

  @override
  void initState() {
    super.initState();
    _life = AppLifecycleListener(onResume: _touch);
    _touch();
  }

  void _touch([_]) {
    _timer?.cancel();
    _timer = Timer(Awake.rest, () => setState(() => _awake = false));
    if (!_awake) setState(() => _awake = true);
  }

  @override
  void dispose() {
    _timer?.cancel();
    _life.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Listener(
    behavior: HitTestBehavior.translucent,
    onPointerDown: _touch,
    onPointerUp: _touch,
    onPointerSignal: _touch,
    child: _AwakeScope(awake: _awake, child: widget.child),
  );
}

class _AwakeScope extends InheritedWidget {
  const _AwakeScope({required this.awake, required super.child});

  final bool awake;

  @override
  bool updateShouldNotify(_AwakeScope old) => old.awake != awake;
}
