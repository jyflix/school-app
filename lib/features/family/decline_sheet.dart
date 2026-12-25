import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/core.dart';
import '../../data/data.dart';
import 'family_bits.dart';

/// Offers to say why before declining. Returns the reason, which may be empty,
/// or null when they would rather leave it as it is.
Future<String?> askWhyNot(BuildContext context, LeaveRequest request) {
  final directory = context.read<DirectoryStore>();
  final person = directory.find(request.personId);
  final asker = directory.nameOf(request.requestedBy);
  final approved = request.status == LeaveStatus.approved;
  final covered = context.read<LeaveStore>().hasCover(
    request,
    from: request.from,
  );
  return showSheet<String>(
    context,
    title: approved ? 'Decline it after all?' : 'Decline this request?',
    message:
        '${directory.nameOf(request.personId)}, '
        '${Fmt.count(request.schoolDays, 'school day')}. '
        '${approved && covered ? 'Cover for their lessons is called off. ' : ''}'
        '$asker will see what you write.',
    builder: (_) => _WhyNot(
      ideas: person is Student
          ? const ['There are exams that week', 'Please call me first']
          : const ['Nobody is free to cover', 'Could it be another day?'],
      keep: approved ? 'Keep it approved' : 'Keep it waiting',
    ),
  );
}

class _WhyNot extends StatefulWidget {
  const _WhyNot({required this.ideas, required this.keep});

  final List<String> ideas;

  /// What the button says that changes nothing.
  final String keep;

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
  Widget build(BuildContext context) => KeepWriting(
    fields: [_text],
    child: Column(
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
          widget.keep,
          wide: true,
          kind: ButtonKind.plain,
          onPressed: () => Navigator.pop(context),
        ),
      ],
    ),
  );
}
