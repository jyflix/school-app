import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../app/nav.dart';
import '../../core/core.dart';
import '../../data/data.dart';

/// Notifications, newest first. Swipe one away, or tap to go to what it is
/// about.
class InboxPage extends StatelessWidget {
  const InboxPage({super.key});

  @override
  Widget build(BuildContext context) {
    final me = context.watch<SessionStore>().me;
    final inbox = context.watch<InboxStore>();
    final alerts = inbox.forPerson(me.id);
    final unread = inbox.unread(me.id);
    final fmt = context.fmt;
    final days = <String, List<AppAlert>>{};
    for (final a in alerts) {
      days.putIfAbsent(fmt.day(a.at), () => []).add(a);
    }
    return PageFrame(
      title: 'Notifications',
      subtitle: unread == 0 ? 'You are up to date' : '$unread new',
      actions: [
        if (unread > 0)
          AppButton(
            'Mark all read',
            small: true,
            kind: ButtonKind.plain,
            onPressed: () => inbox.markAllRead(me.id),
          ),
      ],
      children: [
        if (alerts.isEmpty)
          const EmptyState(
            title: 'Nothing new',
            message: 'When something needs you, it will show up here.',
          ),
        for (final MapEntry(key: day, value: list) in days.entries)
          Section(
            title: day,
            top: day == days.keys.first ? 4 : 26,
            child: Column(
              children: [
                for (final a in list) _AlertTile(a, key: ValueKey(a.id)),
              ],
            ),
          ),
      ],
    );
  }
}

class _AlertTile extends StatelessWidget {
  const _AlertTile(this.alert, {super.key});

  final AppAlert alert;

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    final inbox = context.read<InboxStore>();
    final urgent = alert.kind == AlertKind.urgent;
    return Dismissible(
      key: ValueKey(alert.id),
      background: const _Bin(end: false),
      secondaryBackground: const _Bin(end: true),
      onDismissed: (_) {
        inbox.dismiss(alert.id);
        Toast.show(
          context,
          'Notification removed',
          icon: Symbols.delete_rounded,
          action: 'Undo',
          onAction: () => inbox.undoDismiss(alert),
        );
      },
      child: ColoredBox(
        color: p.canvas,
        child: RowTile(
          leading: IconMark(
            alert.kind.icon,
            quiet: alert.read,
            color: urgent
                ? p.badText
                : alert.read
                ? p.inkFaint
                : null,
          ),
          title: alert.title,
          titleStyle: alert.read
              ? context.type.row.copyWith(
                  color: p.inkSoft,
                  fontWeight: FontWeight.w500,
                )
              : null,
          subtitle: alert.body,
          trailing: _When(alert),
          onTap: () {
            inbox.markRead(alert.id);
            if (alert.link case final link?) context.openLink(link);
          },
        ),
      ),
    );
  }
}

/// The time it came, and a dot while it is unread.
class _When extends StatelessWidget implements Roomy {
  const _When(this.alert);

  final AppAlert alert;

  @override
  Widget build(BuildContext context) => Flex(
    direction: context.largeText ? Axis.horizontal : Axis.vertical,
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: context.largeText
        ? CrossAxisAlignment.center
        : CrossAxisAlignment.end,
    spacing: context.largeText ? 9 : 6,
    children: [
      Text(context.fmt.time(alert.at), style: context.type.caption),
      AnimatedScale(
        scale: alert.read ? 0 : 1,
        duration: context.motion(Motion.base),
        child: Container(
          width: 9,
          height: 9,
          decoration: BoxDecoration(
            color: context.colors.accent,
            shape: BoxShape.circle,
          ),
        ),
      ),
    ],
  );
}

class _Bin extends StatelessWidget {
  const _Bin({required this.end});

  final bool end;

  @override
  Widget build(BuildContext context) => Align(
    alignment: end
        ? AlignmentDirectional.centerEnd
        : AlignmentDirectional.centerStart,
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 18),
      child: Icon(Symbols.delete_rounded, color: context.colors.badText),
    ),
  );
}
