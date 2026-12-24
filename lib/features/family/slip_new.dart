import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../app/nav.dart';
import '../../core/core.dart';
import '../../data/data.dart';
import 'family_bits.dart';
import 'keep_writing.dart';
import 'slip_letter.dart';
import 'slip_replies.dart';

/// Writes a permission slip and sends it to the families of some classes.
class NewSlip extends StatefulWidget {
  const NewSlip({super.key});

  @override
  State<NewSlip> createState() => _NewSlipState();
}

class _NewSlipState extends State<NewSlip> {
  final _title = TextEditingController();
  final _text = TextEditingController();
  late Set<String> _classes = {..._homerooms};
  DateTime? _due;
  bool _tried = false;
  int _refused = 0;

  List<String> get _homerooms => [
    for (final c in context.read<DirectoryStore>().homeroomsOf(
      context.read<SessionStore>().me.id,
    ))
      c.id,
  ];

  @override
  void dispose() {
    _title.dispose();
    _text.dispose();
    super.dispose();
  }

  /// The principal may write to any class, a teacher to those they teach.
  List<String> _mine(BuildContext context) {
    final me = context.watch<SessionStore>().me;
    final all = [for (final c in context.watch<DirectoryStore>().classes) c.id];
    if (me.role == Role.admin) return all;
    final taught = {
      ..._homerooms,
      for (final l in context.watch<TimetableStore>().teachingLoad(me.id))
        l.classId,
    };
    return [
      for (final c in all)
        if (taught.contains(c)) c,
    ];
  }

  void _send() {
    final title = _title.text.trim();
    final text = _text.text.trim();
    if (title.isEmpty || text.isEmpty || _classes.isEmpty || _due == null) {
      Haptic.warn(context);
      return setState(() {
        _tried = true;
        _refused++;
      });
    }
    final form = context.read<FamilyStore>().createForm(
      title: title,
      details: text,
      classIds: _classes.toList()..sort(),
      dueOn: _due!,
      createdBy: context.read<SessionStore>().me.id,
    );
    Haptic.success(context);
    Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(
        builder: (_) => SlipReplies(form.id),
        settings: RouteSettings(name: Feature.consents.name),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final directory = context.watch<DirectoryStore>();
    final today = context.select((SchoolClock c) => c.today);
    final me = context.watch<SessionStore>().me;
    final mine = _mine(context);
    final students = [for (final c in _classes) ...directory.studentsIn(c)];
    final parents = {for (final s in students) ...s.guardianIds}.length;
    final all = _classes.length == mine.length;

    final begun = _title.text.trim().isNotEmpty || _text.text.trim().isNotEmpty;

    return KeepWriting(
      begun: begun,
      child: PageFrame(
        title: 'New slip',
        bottom: AppButton(
          parents == 0 ? 'Send' : 'Send to ${Fmt.count(parents, 'parent')}',
          wide: true,
          icon: Symbols.send_rounded,
          onPressed: _send,
        ),
        children: [
          const SizedBox(height: 4),
          AppField(
            controller: _title,
            label: 'What it is about',
            hint: 'Trip to the science museum',
            error: _tried && _title.text.trim().isEmpty
                ? 'Give it a title, so parents know what they are signing.'
                : null,
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: 18),
          AppField(
            controller: _text,
            label: 'What parents should know',
            hint: 'What will happen, when, where, and what to bring',
            lines: 5,
            error: _tried && _text.text.trim().isEmpty
                ? 'Write what they are agreeing to.'
                : null,
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: 18),
          Shake(
            trigger: _classes.isEmpty ? _refused : 0,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Labelled(
                  'Which classes',
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      if (mine.length > 3)
                        ChoicePill(
                          all ? 'Clear all' : 'Every class',
                          selected: false,
                          icon: all
                              ? Symbols.remove_done_rounded
                              : Symbols.done_all_rounded,
                          onTap: () => setState(
                            () => _classes = all ? <String>{} : {...mine},
                          ),
                        ),
                      for (final c in mine)
                        ChoicePill(
                          c,
                          selected: _classes.contains(c),
                          icon: _classes.contains(c)
                              ? Symbols.check_rounded
                              : null,
                          onTap: () => setState(
                            () => _classes = _classes.contains(c)
                                ? ({..._classes}..remove(c))
                                : {..._classes, c},
                          ),
                        ),
                    ],
                  ),
                ),
                ProblemLine(
                  _tried && _classes.isEmpty
                      ? 'Choose at least one class.'
                      : null,
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          DateField(
            label: 'Answer by',
            value: _due,
            first: addDays(today, 1),
            last: addDays(today, 180),
            schoolDaysOnly: true,
            error: _tried && _due == null
                ? 'Pick the last day to answer.'
                : null,
            onChanged: (d) => setState(() => _due = d),
          ),
          Unfold(
            open: begun,
            child: Section(
              title: 'What parents will see',
              child: SlipLetter(
                ConsentForm(
                  id: 'preview',
                  title: _title.text.trim().isEmpty
                      ? 'No title yet'
                      : _title.text.trim(),
                  details: _text.text.trim(),
                  classIds: _classes.toList(),
                  dueOn: _due ?? today,
                  createdBy: me.id,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
