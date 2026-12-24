import 'package:material_ui/material_ui.dart';

import '../core/core.dart';

/// Moods, told as weather. Index 0 is level 1.
const moodWeather = <({String name, IconData icon, String reply})>[
  (
    name: 'Stormy',
    icon: Symbols.thunderstorm_rounded,
    reply: 'That sounds hard. You do not have to sort it out alone.',
  ),
  (
    name: 'Rainy',
    icon: Symbols.rainy_rounded,
    reply: 'Rough day. It is fine to ask someone for help.',
  ),
  (
    name: 'Cloudy',
    icon: Symbols.cloud_rounded,
    reply: 'Thanks for saying so. Go easy on yourself.',
  ),
  (
    name: 'Fair',
    icon: Symbols.partly_cloudy_day_rounded,
    reply: 'Good to hear.',
  ),
  (name: 'Sunny', icon: Symbols.sunny_rounded, reply: 'Lovely. Pass it on.'),
];

/// Five kinds of weather to pick from.
class MoodPicker extends StatelessWidget {
  const MoodPicker({super.key, required this.level, required this.onPick});

  /// 1 to 5, or null when nothing is picked yet.
  final int? level;
  final ValueChanged<int> onPick;

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    // Five names side by side leave no room for very large text.
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.15,
      child: Row(
        children: [
          for (final (i, w) in moodWeather.indexed)
            Expanded(
              child: Pressable(
                onTap: () => onPick(i + 1),
                selected: level == i + 1,
                label: w.name,
                excludeChildSemantics: true,
                dip: .88,
                child: Column(
                  children: [
                    AnimatedScale(
                      scale: level == i + 1 ? 1.08 : 1,
                      duration: context.motion(Motion.slow),
                      curve: Motion.pop,
                      child: AnimatedContainer(
                        duration: context.motion(Motion.base),
                        width: 54,
                        height: 54,
                        decoration: BoxDecoration(
                          color: level == i + 1 ? p.sun : p.surface,
                          shape: BoxShape.circle,
                        ),
                        child: FillIcon(
                          w.icon,
                          size: 28,
                          fill: level == i + 1 ? 1 : 0,
                          color: level == i + 1 ? p.onSun : p.inkSoft,
                        ),
                      ),
                    ),
                    const SizedBox(height: 7),
                    Text(
                      w.name,
                      maxLines: 1,
                      softWrap: false,
                      overflow: TextOverflow.visible,
                      style: context.type.caption.copyWith(
                        color: level == i + 1 ? p.ink : p.inkFaint,
                        fontWeight: level == i + 1
                            ? FontWeight.w700
                            : FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}
