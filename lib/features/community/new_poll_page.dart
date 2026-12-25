import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/core.dart';
import '../../data/data.dart';
import 'looks.dart';

/// Asks the school to vote on something.
class NewPollPage extends StatefulWidget {
  const NewPollPage({super.key});

  @override
  State<NewPollPage> createState() => _NewPollPageState();
}

class _NewPollPageState extends State<NewPollPage> {
  static const _most = 6;

  final _question = TextEditingController();
  final _options = [TextEditingController(), TextEditingController()];
  late final Person _me = context.read<SessionStore>().me;
  late Audience? _audience = AudienceField.initial(context, _me);
  late DateTime _closes = addDays(dayOf(context.read<SchoolClock>().now), 7);
  bool _tried = false;
  int _refused = 0;

  @override
  void dispose() {
    _question.dispose();
    for (final o in _options) {
      o.dispose();
    }
    super.dispose();
  }

  List<String> get _answers => [
    for (final o in _options)
      if (o.text.trim().isNotEmpty) o.text.trim(),
  ];

  String? get _questionError =>
      _tried && _question.text.trim().isEmpty ? 'Write the question.' : null;

  String? get _optionsError {
    if (!_tried) return null;
    if (_answers.length < 2) return 'Give people at least two choices.';
    final seen = {for (final a in _answers) a.toLowerCase()};
    return seen.length < _answers.length ? 'Two choices are the same.' : null;
  }

  void _save() {
    setState(() => _tried = true);
    final audience = _audience;
    if (_questionError != null || _optionsError != null || audience == null) {
      setState(() => _refused++);
      Haptic.warn(context);
      if (audience == null) Toast.problem(context, AudienceField.missing);
      return;
    }
    context.read<CommunityStore>().createPoll(
      question: _question.text.trim(),
      options: _answers,
      authorId: _me.id,
      closesAt: _closes.add(const Duration(hours: 17)),
      audience: audience,
    );
    Haptic.success(context);
    Toast.show(context, 'Poll sent out', icon: Symbols.how_to_vote_rounded);
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    return KeepWriting(
      fields: [_question, ..._options],
      child: PageFrame(
        title: 'New poll',
        bottom: AppButton('Send poll', wide: true, onPressed: _save),
        children: [
          Shake(
            trigger: _refused,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                AppField(
                  label: 'Question',
                  controller: _question,
                  hint: 'Where should we go for the end of term trip?',
                  error: _questionError,
                  lines: 2,
                  maxLength: 120,
                  onChanged: (_) => setState(() {}),
                ),
                const SizedBox(height: 22),
                const FieldLabel('Choices'),
                const SizedBox(height: 7),
                Resize(
                  child: Column(
                    spacing: 10,
                    children: [
                      for (final (i, option) in _options.indexed)
                        Row(
                          key: ObjectKey(option),
                          children: [
                            Expanded(
                              child: AppField(
                                controller: option,
                                hint: 'Choice ${i + 1}',
                                action: i == _options.length - 1
                                    ? TextInputAction.done
                                    : null,
                                maxLength: 50,
                                onChanged: (_) => setState(() {}),
                              ),
                            ),
                            if (_options.length > 2)
                              RoundButton(
                                icon: Symbols.close_rounded,
                                label: 'Remove choice ${i + 1}',
                                color: p.inkFaint,
                                onTap: () => setState(() {
                                  final gone = _options.removeAt(i);
                                  WidgetsBinding.instance.addPostFrameCallback(
                                    (_) => gone.dispose(),
                                  );
                                }),
                              ),
                          ],
                        ),
                    ],
                  ),
                ),
                Unfold(
                  open: _optionsError != null,
                  child: Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(
                      _optionsError ?? '',
                      style: context.type.small.copyWith(color: p.badText),
                    ),
                  ),
                ),
                if (_options.length < _most) ...[
                  const SizedBox(height: 10),
                  Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: AppButton(
                      'Add a choice',
                      icon: Symbols.add_rounded,
                      kind: ButtonKind.soft,
                      small: true,
                      onPressed: () =>
                          setState(() => _options.add(TextEditingController())),
                    ),
                  ),
                ],
                const SizedBox(height: 22),
                DateField(
                  label: 'Last day to vote',
                  value: _closes,
                  first: addDays(dayOf(context.fmt.now), 1),
                  last: addDays(context.fmt.now, 90),
                  onChanged: (d) => setState(() => _closes = d),
                ),
                const SizedBox(height: 22),
                AudienceField(
                  me: _me,
                  value: _audience,
                  onChanged: (a) => setState(() => _audience = a),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
