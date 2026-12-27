import 'dart:math' as math;

import 'package:material_symbols_icons/symbols.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/models/people.dart';
import '../motion/motion.dart';
import '../motion/pressable.dart';
import '../motion/reveal.dart';
import '../motion/tap_guard.dart';
import '../sky/sky_painter.dart';
import '../theme/theme.dart';
import 'buttons.dart';
import 'roomy.dart';

// Toasts ----------------------------------------------------------------------

class _ToastData {
  const _ToastData(
    this.message,
    this.icon,
    this.action,
    this.onAction,
    this.tone,
  );

  final String message;
  final IconData? icon;
  final String? action;
  final VoidCallback? onAction;
  final bool tone;
}

/// Short messages that slide up, say what happened, and leave.
abstract final class Toast {
  static void show(
    BuildContext context,
    String message, {
    IconData icon = Symbols.check_circle_rounded,
    String? action,
    VoidCallback? onAction,
  }) =>
      _host(context)?._show(_ToastData(message, icon, action, onAction, true));

  /// Something went wrong, in words that say what to do next.
  static void problem(
    BuildContext context,
    String message, {
    String? action,
    VoidCallback? onAction,
  }) {
    Haptic.warn(context);
    _host(context)?._show(
      _ToastData(message, Symbols.error_rounded, action, onAction, false),
    );
  }

  /// Sends the current message away early, e.g. because it would cover a button.
  static void clear(BuildContext context) => _host(context)?._dismiss();

  static _ToastHostState? _host(BuildContext context) =>
      context.getInheritedWidgetOfExactType<_ToastScope>()?.host ??
      context.findAncestorStateOfType<_ToastHostState>();
}

class _ToastScope extends InheritedWidget {
  const _ToastScope({required this.host, required super.child});

  final _ToastHostState host;

  @override
  bool updateShouldNotify(_ToastScope old) => false;
}

/// Something at the bottom of a page that a toast must not cover, such as its
/// main button. While the page is the one in use, toasts sit above it.
class ToastFloor extends StatefulWidget {
  const ToastFloor({super.key, required this.child});

  final Widget child;

  @override
  State<ToastFloor> createState() => _ToastFloorState();
}

class _ToastFloorState extends State<ToastFloor> {
  _ToastHostState? _host;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _host ??= Toast._host(context);
    final inUse =
        TickerMode.valuesOf(context).enabled &&
        (ModalRoute.isCurrentOf(context) ?? true);
    inUse ? _host?._floors.add(this) : _host?._floors.remove(this);
  }

  @override
  void dispose() {
    _host?._floors.remove(this);
    super.dispose();
  }

  double? get _top => switch (context.findRenderObject()) {
    final RenderBox box when box.attached && box.hasSize =>
      box.localToGlobal(Offset.zero).dy,
    _ => null,
  };

  @override
  Widget build(BuildContext context) => widget.child;
}

/// Sits above the navigator so a toast outlives the page that raised it.
class ToastHost extends StatefulWidget {
  const ToastHost({super.key, required this.child});

  final Widget child;

  @override
  State<ToastHost> createState() => _ToastHostState();
}

class _ToastHostState extends State<ToastHost>
    with SingleTickerProviderStateMixin {
  _ToastData? _data;
  final _floors = <_ToastFloorState>{};

  static const _arrive = Duration(milliseconds: 360);
  static const _leave = Duration(milliseconds: 220);

  /// In, hold, out, all on one controller so nothing outlives the widget. The
  /// time to read a message stays the same when animations are turned off.
  late final _controller =
      AnimationController(
        vsync: this,
        animationBehavior: AnimationBehavior.preserve,
      )..addStatusListener((s) {
        if (s.isCompleted) setState(() => _data = null);
      });

  /// [part] as a share of the time this toast stays.
  double _share(Duration part) =>
      part.inMicroseconds / _controller.duration!.inMicroseconds;

  bool get _leaving => _controller.value >= 1 - _share(_leave);

  void _show(_ToastData data) {
    setState(() => _data = data);
    _controller
      ..duration = _stay(data)
      ..forward(from: 0);
  }

  /// Long enough to read all of it, and to reach its button. Whoever has the
  /// screen read out gets there more slowly.
  Duration _stay(_ToastData data) {
    final reading = 1400 + 60 * data.message.length;
    final ms = data.action == null
        ? math.max(3200, reading)
        : math.max(5200, reading + 2000);
    return Duration(
      milliseconds: MediaQuery.accessibleNavigationOf(context) ? ms * 3 : ms,
    );
  }

  void _dismiss() {
    if (_data != null && !_leaving) {
      _controller.forward(from: 1 - _share(_leave));
    }
  }

  /// How far from the bottom of the screen a toast sits.
  double _height(BuildContext context) {
    final media = MediaQuery.of(context);
    return _floors.fold(
      media.padding.bottom + media.viewInsets.bottom + 92,
      (height, floor) =>
          math.max(height, media.size.height - (floor._top ?? 1e5) + 10),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => _ToastScope(
    host: this,
    child: Stack(
      children: [
        widget.child,
        if (_data case final data?)
          AnimatedBuilder(
            key: ObjectKey(data),
            animation: _controller,
            builder: (context, child) {
              final t = _controller.value;
              final entering = Motion.pop.transform(
                (t / _share(_arrive)).clamp(0, 1),
              );
              final leaving = Curves.easeIn.transform(
                (1 - (1 - t) / _share(_leave)).clamp(0, 1),
              );
              final shown = context.calm ? 1.0 : entering - leaving;
              return AnimatedPositioned(
                duration: context.motion(Motion.base),
                curve: Motion.enter,
                left: 16,
                right: 16,
                bottom: _height(context),
                child: Opacity(
                  opacity: (shown * 1.4).clamp(0, 1),
                  child: Transform.translate(
                    offset: Offset(0, (1 - shown) * 56),
                    child: child,
                  ),
                ),
              );
            },
            child: Center(child: _body(context, data)),
          ),
      ],
    ),
  );

  Widget _body(BuildContext context, _ToastData data) {
    final p = context.colors;
    final paper = p.canvas;
    // The toast is the page turned inside out, so it takes its colours from
    // the other look.
    final other = Palette.of(
      Role.student,
      p.isDark ? Brightness.light : Brightness.dark,
    );
    final words = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (data.icon != null) ...[
          Icon(
            data.icon,
            size: 22,
            fill: 1,
            color: !data.tone
                ? other.badText
                : data.icon == Symbols.check_circle_rounded
                ? other.goodText
                : paper,
          ),
          const SizedBox(width: 10),
        ],
        Flexible(
          child: Padding(
            padding: EdgeInsetsDirectional.fromSTEB(
              0,
              8,
              data.action == null || context.cramped ? 12 : 0,
              8,
            ),
            child: Text(
              data.message,
              maxLines: context.largeText ? 7 : 3,
              overflow: TextOverflow.ellipsis,
              style: context.type.label.copyWith(
                color: paper,
                fontSize: 15,
                height: 1.3,
              ),
            ),
          ),
        ),
      ],
    );
    final button = data.action == null
        ? null
        : Pressable(
            onTap: () {
              // The second half of a double tap.
              if (_leaving) return;
              _dismiss();
              data.onAction?.call();
            },
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
              child: Text(
                data.action!,
                style: context.type.label.copyWith(
                  color: paper,
                  fontSize: 15,
                  decoration: TextDecoration.underline,
                  decorationColor: paper.withValues(alpha: .6),
                ),
              ),
            ),
          );
    return Semantics(
      liveRegion: true,
      child: Dismissible(
        key: ObjectKey(data),
        direction: DismissDirection.down,
        onDismissed: (_) => setState(() => _data = null),
        child: Material(
          color: p.ink,
          borderRadius: BorderRadius.circular(18),
          child: Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(14, 5, 6, 5),
            child: button == null
                ? words
                // Large words get the whole width, with the button below when
                // they need it.
                : context.cramped
                ? Wrap(
                    alignment: WrapAlignment.end,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [words, button],
                  )
                : Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Flexible(child: words),
                      button,
                    ],
                  ),
          ),
        ),
      ),
    );
  }
}

// Sheets ----------------------------------------------------------------------

/// Slides a sheet up from the bottom. Its content scrolls when it is tall and
/// stays above the keyboard. [key] is that of the whole sheet.
Future<T?> showSheet<T>(
  BuildContext context, {
  Key? key,
  required WidgetBuilder builder,
  String? title,
  String? message,

  /// Colours for the sheet, when they differ from the page's.
  ThemeData? theme,
}) async {
  // A message still on screen would sit on top of the sheet's buttons.
  Toast.clear(context);
  final guard = TapGuard.of(context)?..hold();
  final answer = await showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    useRootNavigator: true,
    useSafeArea: true,
    // What a screen reader calls the page behind it, which closes it.
    barrierLabel: 'Close',
    sheetAnimationStyle: context.calm
        ? AnimationStyle.noAnimation
        : const AnimationStyle(
            duration: Motion.slow,
            curve: Motion.enter,
            reverseDuration: Motion.base,
            reverseCurve: Curves.easeIn,
          ),
    constraints: const BoxConstraints(maxWidth: Layout.maxWidth),
    backgroundColor: theme?.extension<Palette>()?.raised,
    builder: (context) => Theme(
      data: theme ?? Theme.of(context),
      child: _Sheet(
        key: key,
        title: title,
        message: message,
        child: Builder(builder: builder),
      ),
    ),
  );
  guard?.hold();
  return answer;
}

class _Sheet extends StatelessWidget {
  const _Sheet({super.key, this.title, this.message, required this.child});

  final String? title;
  final String? message;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    return AnnotatedRegion(
      // The sheet reaches down behind Android's buttons, over a page that may
      // have asked for the other kind.
      value: overlayFor(p.brightness),
      child: Container(
        // Some of the page stays in sight above it, to tap on.
        constraints: BoxConstraints(
          maxHeight: MediaQuery.heightOf(context) - 24,
        ),
        padding: EdgeInsets.only(
          bottom: MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: SafeArea(
          top: false,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 38,
                  height: 5,
                  margin: const EdgeInsets.only(top: 10, bottom: 6),
                  decoration: BoxDecoration(
                    color: p.line,
                    borderRadius: BorderRadius.circular(3),
                  ),
                ),
              ),
              Flexible(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(
                    Layout.margin,
                    8,
                    Layout.margin,
                    20,
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (title != null)
                        Semantics(
                          headingLevel: 1,
                          child: Text(title!, style: context.type.title),
                        ),
                      if (message != null) ...[
                        const SizedBox(height: 6),
                        Text(
                          message!,
                          style: context.type.body.copyWith(color: p.inkSoft),
                        ),
                      ],
                      if (title != null || message != null)
                        const SizedBox(height: 18),
                      child,
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Asks before doing something that cannot be undone. True when they agree.
Future<bool> confirm(
  BuildContext context, {
  required String title,
  required String message,
  required String action,
  String cancel = 'Cancel',
  bool danger = false,
}) async =>
    await showSheet<bool>(
      context,
      title: title,
      message: message,
      builder: (context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AppButton(
            action,
            wide: true,
            kind: danger ? ButtonKind.danger : ButtonKind.primary,
            onPressed: () => Navigator.pop(context, true),
          ),
          const SizedBox(height: 6),
          AppButton(
            cancel,
            wide: true,
            kind: ButtonKind.plain,
            onPressed: () => Navigator.pop(context, false),
          ),
        ],
      ),
    ) ??
    false;

/// Lets someone pick one thing from a short list. Returns it, or null.
Future<T?> pickOne<T>(
  BuildContext context, {
  required String title,
  required List<T> options,
  required String Function(T) label,
  String Function(T)? detail,
  Widget Function(T)? leading,
  T? selected,
}) => showSheet<T>(
  context,
  title: title,
  builder: (context) => Column(
    children: [
      for (final o in options)
        Pressable(
          onTap: () => Navigator.pop(context, o),
          selected: o == selected,
          dip: .985,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 10),
            child: Row(
              children: [
                if (leading != null) ...[leading(o), const SizedBox(width: 14)],
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(label(o), style: context.type.row),
                      if (detail != null)
                        Text(detail(o), style: context.type.small),
                    ],
                  ),
                ),
                if (o == selected)
                  Icon(
                    Symbols.check_circle_rounded,
                    fill: 1,
                    color: context.colors.accent,
                  ),
              ],
            ),
          ),
        ),
    ],
  ),
);

// Empty states ----------------------------------------------------------------

/// What an empty page looks like: a small scene, a line about why it is empty,
/// and something to do about it.
class EmptyState extends StatelessWidget {
  const EmptyState({
    super.key,
    required this.title,
    this.message,
    this.action,
    this.onAction,
    this.moment = .3,
    this.compact = false,
  });

  final String title;
  final String? message;
  final String? action;
  final VoidCallback? onAction;

  /// The time of day in the picture. Use the morning (.3) for "all done" and
  /// night (1.25) for "nothing here yet".
  final double moment;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    final size = compact ? 92.0 : 148.0;
    return Reveal(
      child: Padding(
        padding: EdgeInsets.symmetric(vertical: compact ? 20 : 44),
        child: Column(
          children: [
            ExcludeSemantics(
              child: ClipOval(
                child: SizedBox.square(
                  dimension: size,
                  child: TweenAnimationBuilder<double>(
                    tween: Tween(begin: -.05, end: moment),
                    duration: context.motion(
                      const Duration(milliseconds: 1400),
                    ),
                    curve: Motion.enter,
                    builder: (context, t, _) => CustomPaint(
                      painter: SkyPainter(
                        t: t,
                        arc: SunArc(
                          width: size,
                          top: size * .3,
                          horizon: size * .68,
                          inset: size * .2,
                        ),
                        hill: p.hill,
                        hillShade: p.hillShade,
                        dark: p.isDark,
                        sunRadius: size * .1,
                        showSundial: false,
                        showClouds: false,
                      ),
                    ),
                  ),
                ),
              ),
            ),
            SizedBox(height: compact ? 14 : 22),
            Text(
              title,
              style: context.type.heading,
              textAlign: TextAlign.center,
            ),
            if (message != null) ...[
              const SizedBox(height: 6),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 320),
                child: Text(
                  message!,
                  style: context.type.small,
                  textAlign: TextAlign.center,
                ),
              ),
            ],
            if (action != null) ...[
              const SizedBox(height: 18),
              AppButton(action!, kind: ButtonKind.soft, onPressed: onAction),
            ],
          ],
        ),
      ),
    );
  }
}
