import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../app/people.dart';
import '../../core/core.dart';
import '../../data/data.dart';
import 'bubble.dart';
import 'field_problem.dart';
import 'question_page.dart';

/// Writing a question. The subject decides who gets it.
class AskPage extends StatefulWidget {
  const AskPage({super.key, this.subjectId});

  /// The subject to start with, when it is already known.
  final String? subjectId;

  @override
  State<AskPage> createState() => _AskPageState();
}

class _AskPageState extends State<AskPage> {
  final _question = TextEditingController();
  final _focus = FocusNode();
  late String? _subjectId = widget.subjectId;
  bool _checked = false;
  bool _sent = false;
  int _refusals = 0;

  @override
  void initState() {
    super.initState();
    _focus.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _question.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _send(String? teacherId) {
    final text = _question.text.trim();
    if (teacherId == null || text.isEmpty) {
      Haptic.warn(context);
      setState(() {
        _checked = true;
        _refusals++;
      });
      return;
    }
    final learning = context.read<LearningStore>();
    final me = context.read<SessionStore>().focusStudent;
    learning.ask(
      studentId: me.id,
      teacherId: teacherId,
      subjectId: _subjectId!,
      question: text,
    );
    Haptic.success(context);
    setState(() => _sent = true);
    // Newest first, and unanswered before answered, so this is the new one.
    final asked = learning.doubts(studentId: me.id).first;
    Navigator.pushReplacement(
      context,
      MaterialPageRoute<void>(builder: (_) => QuestionPage(asked.id)),
    );
  }

  Future<void> _leave() async {
    final go = await confirm(
      context,
      title: 'Leave without asking?',
      message: 'What you have written will be lost.',
      action: 'Throw it away',
      cancel: 'Keep writing',
      danger: true,
    );
    if (go && mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    final type = context.type;
    final me = context.watch<SessionStore>().focusStudent;
    final directory = context.watch<DirectoryStore>();
    final teachers = {
      for (final t in context.watch<TimetableStore>().teachersOf(me.classId))
        t.subjectId: t.teacherId,
    };
    final teacher = directory.find(teachers[_subjectId]);
    final blank = _question.text.trim().isEmpty;
    return PopScope(
      canPop: _sent || blank,
      onPopInvokedWithResult: (popped, _) {
        if (!popped) _leave();
      },
      child: PageFrame(
        title: 'Ask a question',
        bottom: Shake(
          trigger: _refusals,
          child: AppButton(
            teacher == null ? 'Ask' : 'Ask ${teacher.displayName}',
            wide: true,
            onPressed: () => _send(teacher?.id),
          ),
        ),
        children: [
          const FieldLabel('Subject'),
          const SizedBox(height: 9),
          Choices(
            wrap: true,
            value: _subjectId,
            icons: {
              for (final id in teachers.keys) id: SubjectLook.of(id).icon,
            },
            options: [
              for (final s in DirectoryStore.subjects)
                if (teachers.containsKey(s.id)) (s.id, s.name),
            ],
            onChanged: (id) => setState(() => _subjectId = id),
          ),
          FieldProblem(
            'Choose a subject, so it goes to the right teacher',
            show: _checked && teacher == null,
          ),
          Unfold(
            open: teacher != null,
            child: Padding(
              padding: const EdgeInsets.only(top: 18),
              child: Swap(
                value: teacher?.id,
                child: teacher == null
                    ? const SizedBox(width: double.infinity)
                    : Row(
                        children: [
                          Avatar(teacher),
                          const SizedBox(width: 13),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(teacher.displayName, style: type.row),
                                Text(
                                  describe(context, teacher),
                                  style: type.small,
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
              ),
            ),
          ),
          const SizedBox(height: 26),
          const FieldLabel('Your question'),
          const SizedBox(height: 9),
          Bubble(
            mine: true,
            color: p.surface,
            focused: _focus.hasFocus,
            child: Semantics(
              label: 'Your question',
              child: TextField(
                controller: _question,
                focusNode: _focus,
                minLines: 4,
                maxLines: 10,
                textCapitalization: TextCapitalization.sentences,
                keyboardType: TextInputType.multiline,
                style: type.body.copyWith(fontSize: 17.5),
                onChanged: (_) => setState(() {}),
                decoration: InputDecoration(
                  isCollapsed: true,
                  filled: false,
                  border: InputBorder.none,
                  enabledBorder: InputBorder.none,
                  focusedBorder: InputBorder.none,
                  hintText: 'Say what you tried and where you got stuck',
                  hintMaxLines: 3,
                  hintStyle: type.body.copyWith(
                    fontSize: 17.5,
                    color: p.inkFaint,
                  ),
                ),
              ),
            ),
          ),
          FieldProblem('Write your question first', show: _checked && blank),
        ],
      ),
    );
  }
}
