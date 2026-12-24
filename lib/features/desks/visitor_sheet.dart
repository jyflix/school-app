import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../app/contact.dart';
import '../../core/core.dart';
import '../../data/data.dart';
import 'sign_in.dart';

/// Opens the details of one visit, with what the desk can do about it.
Future<void> showVisitor(BuildContext context, Visitor visitor) => showSheet(
  context,
  title: visitor.name,
  message: visitor.purpose,
  // The page behind outlives the sheet, so the next page opens from there.
  builder: (_) => _VisitorSheet(visitor.id, page: context),
);

/// Signs someone out, and offers to put them back.
void signOutVisitor(BuildContext context, Visitor visitor) {
  final desk = context.read<FrontDeskStore>()..signOut(visitor.id);
  Haptic.success(context);
  Toast.show(
    context,
    '${visitor.name} signed out',
    action: 'Undo',
    onAction: () => desk.undoSignOut(visitor.id),
  );
}

class _VisitorSheet extends StatelessWidget {
  const _VisitorSheet(this.id, {required this.page});

  final String id;
  final BuildContext page;

  @override
  Widget build(BuildContext context) {
    final visitor = context
        .watch<FrontDeskStore>()
        .visitors
        .where((v) => v.id == id)
        .firstOrNull;
    if (visitor == null) return const SizedBox.shrink();
    final fmt = context.fmt;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Facts([
          (
            'Here to see',
            context.read<DirectoryStore>().nameOf(visitor.hostId),
          ),
          ('Badge', '${visitor.badge}'),
          ('Came in', fmt.dayTime(visitor.arrivedAt)),
          if (visitor.leftAt case final left?) ('Left', fmt.dayTime(left)),
          ('Phone', visitor.phone),
        ]),
        const SizedBox(height: 18),
        AppButton(
          'Call ${visitor.name}',
          icon: Symbols.call_rounded,
          kind: ButtonKind.soft,
          wide: true,
          onPressed: () => callNumber(context, visitor.phone),
        ),
        const SizedBox(height: 10),
        if (visitor.isInside)
          AppButton(
            'Sign out',
            wide: true,
            onPressed: () {
              Navigator.pop(context);
              signOutVisitor(page, visitor);
            },
          )
        else
          AppButton(
            'Sign in again',
            wide: true,
            onPressed: () {
              Navigator.pop(context);
              signInVisitor(page, place: 'visitors', again: visitor);
            },
          ),
      ],
    );
  }
}
