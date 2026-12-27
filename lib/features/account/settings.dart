import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../app/app.dart';
import '../../app/nav.dart';
import '../../app/sun_reveal.dart';
import '../../core/core.dart';
import '../../data/data.dart';
import 'account_sheet.dart';

class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final session = context.watch<SessionStore>();
    final clock = context.watch<SchoolClock>();
    return PageFrame(
      title: 'Settings',
      children: [
        Section(title: 'Look', top: 4, child: _SkySwitch(session)),
        Section(
          title: 'Feel',
          child: Rows(
            children: [
              SwitchRow(
                title: 'Less motion',
                subtitle: 'Turns off travel, bounces and loops',
                value: session.reduceMotion,
                onChanged: (v) => session.setReduceMotion(on: v),
              ),
              SwitchRow(
                title: 'Vibration',
                subtitle: 'Small taps when you press things',
                value: session.haptics,
                onChanged: (v) => session.setHaptics(on: v),
              ),
            ],
          ),
        ),
        Section(
          title: 'Demo school',
          child: Rows(
            children: [
              SwitchRow(
                title: 'Use the real time',
                subtitle: clock.useRealTime
                    ? 'Following your device\u2019s clock'
                    : clock.isShifted
                    ? 'The demo keeps to school hours, so it is '
                          '${context.fmt.time(clock.now)} here'
                    : 'After hours, the demo stays on a school morning',
                value: clock.useRealTime,
                onChanged: (v) => session.setRealTime(on: v),
              ),
              RowTile(
                title: 'Start the demo again',
                subtitle: 'Undo every change made on this device',
                onTap: () => _reset(context),
              ),
            ],
          ),
        ),
        Section(
          title: 'This app',
          child: Rows(
            children: [
              RowTile(
                title: 'About Sundial',
                onTap: () => context.open(Feature.about),
              ),
              RowTile(title: 'Sign out', onTap: () => signOut(context)),
            ],
          ),
        ),
      ],
    );
  }

  Future<void> _reset(BuildContext context) async {
    final sure = await confirm(
      context,
      title: 'Start the demo again?',
      message:
          'Homework, messages, payments and everything else go back to how '
          'they were on day one.',
      action: 'Start again',
      danger: true,
    );
    if (!sure || !context.mounted) return;
    final controls = context.read<AppControls>();
    final size = MediaQuery.sizeOf(context);
    SunReveal.run(
      context,
      controls.resetDemo,
      origin: size.center(Offset.zero),
    );
  }
}

/// Light, dark or automatic, as a small sky you can change.
class _SkySwitch extends StatelessWidget {
  const _SkySwitch(this.session);

  final SessionStore session;

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ExcludeSemantics(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(Corners.panel),
            child: SizedBox(
              height: 132,
              child: LayoutBuilder(
                builder: (context, box) => TweenAnimationBuilder<double>(
                  tween: Tween(end: p.isDark ? 1.2 : .34),
                  duration: context.motion(const Duration(milliseconds: 1400)),
                  curve: Motion.move,
                  builder: (context, t, _) => CustomPaint(
                    painter: SkyPainter(
                      t: t,
                      arc: SunArc(width: box.maxWidth, top: 38, horizon: 100),
                      hill: p.hill,
                      hillShade: p.hillShade,
                      sunRadius: 17,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 12),
        Builder(
          builder: (context) => Segments(
            options: const [
              (Appearance.system, 'Automatic'),
              (Appearance.light, 'Light'),
              (Appearance.dark, 'Dark'),
            ],
            value: session.appearance,
            onChanged: (v) {
              final before = Theme.of(context).brightness;
              final after = switch (v) {
                Appearance.light => Brightness.light,
                Appearance.dark => Brightness.dark,
                Appearance.system => MediaQuery.platformBrightnessOf(context),
              };
              before == after
                  ? session.setAppearance(v)
                  : SunReveal.run(context, () => session.setAppearance(v));
            },
          ),
        ),
      ],
    );
  }
}
