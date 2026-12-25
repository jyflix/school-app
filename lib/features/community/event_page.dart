import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../app/close_page.dart';
import '../../app/people.dart';
import '../../core/core.dart';
import '../../data/data.dart';
import 'calendar_leaf.dart';
import 'looks.dart';
import 'one_step.dart';

/// One event: when, where, and whether you are coming.
class EventPage extends StatelessWidget {
  const EventPage({super.key, required this.eventId});

  final String eventId;

  @override
  Widget build(BuildContext context) {
    final community = context.watch<CommunityStore>();
    final me = context.watch<SessionStore>().me;
    final event = community
        .eventsFor(me.id)
        .where((e) => e.id == eventId)
        .firstOrNull;
    if (event == null) {
      return PageFrame(
        title: 'Calendar',
        children: [
          if (community.event(eventId) case final other?)
            notForYou('event', other.audience)
          else
            const EmptyState(
              title: 'This event was removed',
              message: 'Look in the calendar for what is coming up.',
              moment: 1.25,
            ),
        ],
      );
    }
    final p = context.colors;
    final type = context.type;
    final fmt = context.fmt;
    final color = event.kind.colorIn(p);
    final over = event.endsAt.isBefore(fmt.now);
    final owns = event.createdBy == me.id || me.role == Role.admin;
    // Whoever added it for others is told who is coming, not asked.
    final invited = context.read<DirectoryStore>().inAudience(
      me,
      event.audience,
    );
    final leaf = Reveal(
      scale: .94,
      child: TearOffCalendar(date: event.startsAt, color: color),
    );
    final facts = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 4),
        Text(_countdown(fmt, event), style: type.title),
        const SizedBox(height: 12),
        _Line(
          Symbols.schedule_rounded,
          event.allDay
              ? sameDay(event.startsAt, event.endsAt)
                    ? 'All day'
                    : 'All day, until ${fmt.shortDate(event.endsAt)}'
              : '${fmt.time(event.startsAt)} to '
                    '${fmt.time(event.endsAt)}',
        ),
        _Line(Symbols.location_on_rounded, event.place),
        _Line(event.kind.icon, event.kind.label),
      ],
    );
    return PageFrame(
      title: event.title,
      actions: [
        if (owns)
          RoundButton(
            icon: Symbols.delete_rounded,
            label: 'Remove event',
            onTap: () => _remove(context, event),
          ),
      ],
      children: [
        if (context.cramped) ...[
          Center(child: leaf),
          const SizedBox(height: 14),
          facts,
        ] else
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              leaf,
              const SizedBox(width: 20),
              Expanded(child: facts),
            ],
          ),
        const SizedBox(height: 26),
        Text(event.about, style: type.body.copyWith(fontSize: 17)),
        if (!over && event.kind != EventKind.holiday) ...[
          const SizedBox(height: 18),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: _Remind(event),
          ),
        ],
        if (event.asksReply)
          Section(
            title: over
                ? 'Who came'
                : invited
                ? 'Are you coming?'
                : 'Who is coming',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (!over && invited) ...[
                  OneStep(
                    value: event.rsvps[me.id],
                    child: _Replies(
                      value: event.rsvps[me.id],
                      onChanged: (r) {
                        community.reply(event.id, me.id, r);
                        if (r == Rsvp.going) Haptic.success(context);
                      },
                    ),
                  ),
                  const SizedBox(height: 18),
                ],
                _Guests(event, me: me, over: over),
              ],
            ),
          ),
      ],
    );
  }

  static String _countdown(Fmt fmt, SchoolEvent e) {
    if (e.endsAt.isBefore(fmt.now)) {
      return 'This was ${fmt.dayInline(e.startsAt)}';
    }
    if (!e.startsAt.isAfter(fmt.now)) return 'Happening now';
    final days = (dayOf(e.startsAt).difference(dayOf(fmt.now)).inHours / 24)
        .round();
    return switch (days) {
      0 => 'Today',
      1 => 'Tomorrow',
      _ => 'In $days days',
    };
  }

  Future<void> _remove(BuildContext context, SchoolEvent event) async {
    final community = context.read<CommunityStore>();
    final yes = await confirm(
      context,
      title: 'Remove this event?',
      message: event.endsAt.isBefore(context.fmt.now)
          ? 'It will disappear from everyone\u2019s calendar.'
          : 'It will disappear from everyone\u2019s calendar. Whoever was '
                'coming will hear that it is off.',
      action: 'Remove',
      danger: true,
    );
    if (!yes || !context.mounted) return;
    final me = context.read<SessionStore>().me.id;
    Toast.show(context, 'Event removed', icon: Symbols.delete_rounded);
    await closeThen(context, () => community.removeEvent(event.id, by: me));
  }
}

class _Line extends StatelessWidget {
  const _Line(this.icon, this.text);

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 9),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 20, color: context.colors.inkFaint),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            text,
            style: context.type.small.copyWith(color: context.colors.ink),
          ),
        ),
      ],
    ),
  );
}

/// Puts the event on the person's own to-do list.
class _Remind extends StatelessWidget {
  const _Remind(this.event);

  final SchoolEvent event;

  @override
  Widget build(BuildContext context) {
    final learning = context.watch<LearningStore>();
    final me = context.read<SessionStore>().me.id;
    final day = dayOf(event.startsAt);
    final added = learning
        .tasksFor(me)
        .any((t) => t.title == event.title && sameDay(t.due, day));
    return AppButton(
      added ? 'On your to-do list' : 'Add to my to-do list',
      icon: added ? Symbols.check_rounded : Symbols.checklist_rounded,
      kind: ButtonKind.soft,
      small: true,
      onPressed: added
          ? null
          : () {
              learning.addTask(me, event.title, day);
              Haptic.tap(context);
            },
    );
  }
}

class _Replies extends StatelessWidget {
  const _Replies({required this.value, required this.onChanged});

  final Rsvp? value;
  final ValueChanged<Rsvp?> onChanged;

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    const options = [
      (Rsvp.going, 'Going', Symbols.check_circle_rounded),
      (Rsvp.maybe, 'Maybe', Symbols.help_rounded),
      (Rsvp.no, 'Not going', Symbols.cancel_rounded),
    ];
    return Row(
      spacing: 10,
      children: [
        for (final (reply, text, icon) in options)
          Expanded(
            child: Pressable(
              selected: value == reply,
              label: text,
              excludeChildSemantics: true,
              dip: .94,
              onTap: () => onChanged(value == reply ? null : reply),
              child: AnimatedContainer(
                duration: context.motion(Motion.base),
                curve: Motion.enter,
                padding: const EdgeInsets.symmetric(
                  vertical: 14,
                  horizontal: 4,
                ),
                decoration: BoxDecoration(
                  color: value == reply ? p.accent : p.surface,
                  borderRadius: BorderRadius.circular(Corners.tile),
                ),
                child: Column(
                  children: [
                    AnimatedScale(
                      scale: value == reply ? 1.12 : 1,
                      duration: context.motion(Motion.slow),
                      curve: Motion.pop,
                      child: FillIcon(
                        icon,
                        fill: value == reply ? 1 : 0,
                        size: 28,
                        color: value == reply ? p.onAccent : p.inkSoft,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      text,
                      textAlign: TextAlign.center,
                      style: context.type.label.copyWith(
                        fontSize: 14.5,
                        color: value == reply ? p.onAccent : p.ink,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// How many are coming, with the faces of the ones you know.
class _Guests extends StatelessWidget {
  const _Guests(this.event, {required this.me, required this.over});

  final SchoolEvent event;
  final Person me;
  final bool over;

  @override
  Widget build(BuildContext context) {
    final directory = context.watch<DirectoryStore>();
    // Whoever has left the school, or the class it is for, is not coming. What
    // was said before an event that is over stays as it was.
    final asked = {for (final p in directory.reach(this.event.audience)) p.id};
    final event = over
        ? this.event
        : this.event.copyWith(
            rsvps: {
              for (final MapEntry(:key, :value) in this.event.rsvps.entries)
                if (asked.contains(key)) key: value,
            },
          );
    final going = event.count(Rsvp.going);
    final maybe = event.count(Rsvp.maybe);
    final known = [
      for (final MapEntry(:key, :value) in event.rsvps.entries)
        if (value == Rsvp.going)
          if (directory.find(key) case final person?
              when person.id != me.id && canFind(me, person))
            person,
    ];
    if (going + maybe == 0) {
      return Text(
        over ? 'Nobody replied.' : 'No replies yet.',
        style: context.type.small,
      );
    }
    return Pressable(
      onTap: known.isEmpty
          ? null
          : () => showSheet<void>(
              context,
              title: 'Coming to ${event.title}',
              builder: (context) => Rows(
                indent: 58,
                children: [for (final p in known) PersonTile(p)],
              ),
            ),
      child: Row(
        children: [
          if (known.isNotEmpty) ...[
            AvatarStack(known),
            const SizedBox(width: 12),
          ],
          Expanded(
            child: Swap(
              value: going,
              child: Text(
                over
                    ? '$going said they were going'
                    : maybe == 0
                    ? '$going going'
                    : '$going going, $maybe maybe',
                style: context.type.small,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
