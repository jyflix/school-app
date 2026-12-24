import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../app/nav.dart';
import '../../data/data.dart';
import 'family_bits.dart';
import 'health_card.dart';
import 'sick_bay.dart';

/// Health: one student's card for them and their parents, the sick bay for the
/// front desk.
class HealthPage extends StatefulWidget {
  const HealthPage({super.key, this.id});

  /// A student to show.
  final String? id;

  @override
  State<HealthPage> createState() => _HealthPageState();
}

class _HealthPageState extends State<HealthPage> {
  /// Holds the child from the link until the rest of the app has caught up.
  late String? _linked = widget.id;

  @override
  void initState() {
    super.initState();
    final session = context.read<SessionStore>();
    if (widget.id == null || session.me is! Guardian) return;
    // The switch at the top should agree with the page, but the store cannot
    // change while the page is being built.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final children = context.read<DirectoryStore>().childrenOf(session.me.id);
      if (children.any((c) => c.id == widget.id)) {
        session.pickChild(widget.id!);
        setState(() => _linked = null);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final session = context.watch<SessionStore>();
    final directory = context.watch<DirectoryStore>();
    final desk = session.me.role == Role.frontDesk;
    final id = _linked;
    if (id == null) {
      return desk ? const SickBay() : HealthCard(session.focusStudent);
    }
    final student = directory.find(id);
    final allowed =
        student is Student &&
        (desk ||
            student.id == session.me.id ||
            student.guardianIds.contains(session.me.id));
    if (!allowed) {
      return const GonePage(
        Feature.health,
        title: 'Nothing to show here',
        message:
            'That student may have left, or their card is not yours to '
            'see.',
      );
    }
    return HealthCard(student, forDesk: desk);
  }
}
