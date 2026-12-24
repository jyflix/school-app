import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/core.dart';
import '../../data/data.dart';
import 'family_bits.dart';

/// Offers to say why before declining. Returns the reason, which may be empty,
/// or null when they would rather leave it waiting.
Future<String?> askWhyNot(BuildContext context, LeaveRequest request) {
  final directory = context.read<DirectoryStore>();
  final person = directory.find(request.personId);
  final asker = directory.nameOf(request.requestedBy);
  return showSheet<String>(
    context,
    title: 'Decline this request?',
    message:
        '${directory.nameOf(request.personId)}, '
        '${Fmt.count(request.schoolDays, 'school day')}. '
        '$asker will see what you write.',
    builder: (_) => _WhyNot(
      ideas: person is Student
          ? const ['There are exams that week', 'Please call me first']
          : const ['Nobody is free to cover', 'Could it be another day?'],
    ),
  );
}

class _WhyNot extends StatefulWidget {
  const _WhyNot({required this.ideas});

  final List<String> ideas;

  @override
  State<_WhyNot> createState() => _WhyNotState();
}

class _WhyNotState extends State<_WhyNot> {
  final _text = TextEditingController();

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      IdeaField(
        controller: _text,
        label: 'Reason, if you want to give one',
        hint: 'A few words help them plan',
        lines: 2,
        ideas: widget.ideas,
        onChanged: () {},
      ),
      const SizedBox(height: 18),
      AppButton(
        'Decline',
        wide: true,
        kind: ButtonKind.danger,
        onPressed: () => Navigator.pop(context, _text.text.trim()),
      ),
      const SizedBox(height: 6),
      AppButton(
        'Keep it waiting',
        wide: true,
        kind: ButtonKind.plain,
        onPressed: () => Navigator.pop(context),
      ),
    ],
  );
}
