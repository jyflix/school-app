import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/core.dart';
import '../data/data.dart';
import '../features/account/account_sheet.dart';
import 'nav.dart';

/// The frame of every role's Today page: the sky, then whatever that role needs
/// to know now.
class TodayFrame extends StatelessWidget {
  const TodayFrame({
    super.key,
    required this.momentAt,
    this.onTapMoment,
    this.scrubbing,
    required this.children,
  });

  /// What this person is doing at a minute of the day. Shown on the hill, and
  /// updated live while the sun is dragged.
  final DayMoment Function(int minute) momentAt;
  final void Function(int minute)? onTapMoment;

  /// Set to the minute under the sun while it is being dragged, so the page can
  /// follow along.
  final ValueNotifier<int?>? scrubbing;

  /// Laid out in a column. Usually [Section]s.
  final List<Widget> children;

  static final dial = DayDial(
    start: TimetableStore.dayStart,
    end: TimetableStore.dayEnd,
    stops: [for (final b in TimetableStore.bells) (start: b.start, end: b.end)],
  );

  @override
  Widget build(BuildContext context) {
    final session = context.watch<SessionStore>();
    final me = session.me;
    final unread = context.watch<InboxStore>().unread(me.id);
    // The greeting changes at noon, whoever is reading it.
    context.select((SchoolClock c) => (c.today, c.now.hour));
    return Scaffold(
      body: CustomScrollView(
        physics: const AlwaysScrollableScrollPhysics(
          parent: BouncingScrollPhysics(),
        ),
        slivers: [
          SkyHero(
            greeting: '${context.fmt.greeting}, ${me.firstName}',
            dial: dial,
            momentAt: momentAt,
            onTapMoment: onTapMoment,
            scrubbing: scrubbing,
            hint: session.knowsSun ? null : 'Drag the sun',
            onHintUsed: session.learnSun,
            actions: [
              (color) => Swing(
                nudge: unread,
                angle: unread == 0 ? 0 : .3,
                child: RoundButton(
                  icon: Feature.inbox.icon,
                  label: 'Notifications',
                  color: color,
                  badge: unread,
                  onTap: () => context.open(Feature.inbox),
                ),
              ),
              (_) => Pressable(
                onTap: () => showAccountSheet(context),
                label: 'Your account',
                excludeChildSemantics: true,
                dip: .9,
                radius: 24,
                child: Padding(
                  padding: const EdgeInsets.all(4),
                  child: Avatar(me, size: 38),
                ),
              ),
            ],
          ),
          SliverPadding(
            padding: EdgeInsets.symmetric(
              horizontal: PageFrame.margin(context),
            ),
            sliver: SliverToBoxAdapter(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final (i, child) in children.indexed)
                    Reveal(order: i + 3, child: child),
                ],
              ),
            ),
          ),
          const SliverToBoxAdapter(child: SizedBox(height: 36)),
        ],
      ),
    );
  }
}

/// What the bell schedule says for a minute outside a lesson: before school, a
/// break, after the last bell, or a day without school.
///
/// Every role's Today page falls back on this.
DayMoment bellMoment(BuildContext context, int minute, {String? after}) {
  final fmt = context.fmt;
  final next = nextSchoolDay(fmt.now);
  final again = daysBetween(fmt.now, next) == 1
      ? 'tomorrow'
      : 'on ${fmt.dayInline(next)}';
  if (!isSchoolDay(fmt.now)) {
    return DayMoment(
      eyebrow: fmt.weekday(fmt.now),
      title: 'No school today',
      detail: 'Back $again',
      live: false,
    );
  }
  if (minute < TimetableStore.dayStart) {
    return DayMoment(
      eyebrow: 'Before school',
      title: 'First bell at ${fmt.minute(TimetableStore.dayStart)}',
      detail: 'In ${Fmt.minutes(TimetableStore.dayStart - minute)}',
      live: false,
    );
  }
  final period = TimetableStore.periodAt(minute);
  if (period == null || minute >= TimetableStore.dayEnd) {
    return DayMoment(
      eyebrow: 'After school',
      title: 'School is out',
      detail: after ?? 'See you $again',
      live: false,
    );
  }
  return periodMoment(context, period, minute);
}

/// A stretch of the school day by its name, such as a break: how much is left
/// of it, or its hours when it is only the sun that has been dragged there.
DayMoment periodMoment(
  BuildContext context,
  Period period,
  int minute, {
  String? title,
}) {
  final fmt = context.fmt;
  final live = minute == context.read<SchoolClock>().minuteOfDay;
  return DayMoment(
    eyebrow: live
        ? 'Now'
        : '${fmt.bell(period.start)} to ${fmt.minute(period.end)}',
    title: title ?? period.label,
    detail: live
        ? 'Until ${fmt.minute(period.end)}'
        : Fmt.minutes(period.end - period.start),
    badge: live ? '${period.end - minute} min left' : null,
    live: live,
  );
}
