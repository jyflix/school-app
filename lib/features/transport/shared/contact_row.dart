import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../app/contact.dart';
import '../../../app/nav.dart';
import '../../../core/core.dart';
import '../../../data/data.dart';

/// Someone to get hold of: who they are, a button to call and one to write.
class ContactRow extends StatelessWidget {
  const ContactRow(this.person, {super.key, required this.detail});

  final Person person;
  final String detail;

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    final me = context.watch<SessionStore>().me;
    return RowTile(
      leading: Avatar(person, size: 48),
      title: person.displayName,
      subtitle: detail,
      trailing: person.id == me.id
          ? const SizedBox.shrink()
          : Row(
              mainAxisSize: MainAxisSize.min,
              spacing: 8,
              children: [
                RoundButton(
                  icon: Symbols.chat_rounded,
                  label: 'Message ${person.displayName}',
                  background: p.wash,
                  color: p.isDark ? p.ink : p.accent,
                  onTap: () {
                    final thread = context.read<ChatStore>().openWith(
                      me.id,
                      person.id,
                    );
                    context.open(Feature.chat, arg: thread.id);
                  },
                ),
                RoundButton(
                  icon: Symbols.call_rounded,
                  label: 'Call ${person.displayName}',
                  background: p.accent,
                  color: p.onAccent,
                  fill: 1,
                  onTap: () => callNumber(context, person.phone),
                ),
              ],
            ),
    );
  }
}
