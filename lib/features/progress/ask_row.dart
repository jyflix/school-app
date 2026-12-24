import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../app/nav.dart';
import '../../core/core.dart';
import '../../data/data.dart';
import 'fit.dart';

/// Someone the school is waiting for, with a button that opens a chat with
/// them.
class AskRow extends StatelessWidget {
  const AskRow({
    super.key,
    required this.person,
    required this.title,
    required this.subtitle,
  });

  /// Null when nobody is down for the job.
  final Person? person;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    final person = this.person;
    final ask = person == null
        ? null
        : AppButton(
            'Message',
            small: true,
            kind: ButtonKind.soft,
            onPressed: () {
              final me = context.read<SessionStore>().me;
              final thread = context.read<ChatStore>().openWith(
                me.id,
                person.id,
              );
              context.open(Feature.chat, arg: thread.id);
            },
          );
    final below = context.cramped;
    return RowTile(
      leading: Avatar(person),
      title: title,
      subtitleWidget: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(subtitle, style: context.type.small),
          if (below && ask != null) ...[const SizedBox(height: 10), ask],
        ],
      ),
      trailing: below ? null : ask,
    );
  }
}
