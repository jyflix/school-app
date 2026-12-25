import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/core.dart';
import '../../data/data.dart';
import 'gradebook_head.dart';
import 'gradebook_parts.dart';

/// Exam marks for one paper: the average, how they are spread, and a keypad
/// that stays up while you go down the class.
class GradebookPage extends StatefulWidget {
  const GradebookPage({super.key, this.paperId});

  /// The paper to open. Defaults to the one that is part way through.
  final String? paperId;

  @override
  State<GradebookPage> createState() => _GradebookPageState();
}

class _GradebookPageState extends State<GradebookPage> {
  final _rows = <String, GlobalKey>{};
  late String? _paperId = widget.paperId ?? _startWith();

  /// Who the keypad is typing for. Null puts it away.
  String? _studentId;
  String _typed = '';
  String? _problem;

  /// How many digits have been refused, by student.
  final _refused = <String, int>{};

  /// The last mark to land, and how many have.
  String? _landedOn;
  int _landings = 0;

  List<ExamPaper> _papers(ExamStore exams, TimetableStore timetable) => [
    for (final l in timetable.teachingLoad(context.read<SessionStore>().me.id))
      ...exams.papers(classId: l.classId, subjectId: l.subjectId),
  ];

  /// The paper that needs marks most: sat, not released yet, and already begun.
  String? _startWith() {
    final exams = context.read<ExamStore>();
    final now = context.read<SchoolClock>().now;
    final mine = _papers(exams, context.read<TimetableStore>())
      ..sort((a, b) => a.startsAt.compareTo(b.startsAt));
    final sat = mine.where((x) => !x.startsAt.isAfter(now)).toList();
    int released(ExamPaper x) => exams.exam(x.examId).published ? 1 : 0;
    int marked(ExamPaper x) => exams.marksFor(x.id).length;
    final open =
        [
          for (final x in sat)
            if (exams.needsMarks(x)) x,
        ]..sort(
          (a, b) => released(a) != released(b)
              ? released(a).compareTo(released(b))
              : marked(b).compareTo(marked(a)),
        );
    return (open.firstOrNull ?? sat.lastOrNull ?? mine.firstOrNull)?.id;
  }

  int _left(ExamStore exams, ExamPaper paper) => exams
      .sitting(paper)
      .where((s) => exams.mark(paper.id, s.id) == null)
      .length;

  @override
  Widget build(BuildContext context) {
    final exams = context.watch<ExamStore>();
    final timetable = context.watch<TimetableStore>();
    final papers = _papers(exams, timetable);
    final paper = papers.where((x) => x.id == _paperId).firstOrNull;
    if (paper == null) return _nothing(papers);

    context.watch<DirectoryStore>();
    final attendance = context.watch<AttendanceStore>();
    final now = context.watch<SchoolClock>().now;
    final exam = exams.exam(paper.examId);
    final students = exams.sitting(paper);
    final marks = [for (final s in students) ?exams.mark(paper.id, s.id)];
    final left = students.length - marks.length;
    final average = marks.isEmpty ? null : exams.average(paper.id);
    final sat = !paper.startsAt.isAfter(now);
    final typingFor = students.where((s) => s.id == _studentId).firstOrNull;

    return PopScope(
      canPop: typingFor == null,
      onPopInvokedWithResult: (popped, _) {
        if (!popped) _putAway();
      },
      child: PageFrame(
        title: 'Gradebook',
        actions: [
          if (typingFor != null)
            AppButton(
              'Done',
              kind: ButtonKind.plain,
              small: true,
              onPressed: _putAway,
            ),
        ],
        bottom: typingFor != null
            ? MarkKeypad(
                key: ValueKey(paper.id),
                student: typingFor,
                typed: _typed,
                maxMarks: paper.maxMarks,
                average: average?.toStringAsFixed(1),
                left: left,
                shake: _refused.values.fold(0, (a, b) => a + b),
                problem: _problem,
                onKey: _type,
                onBack: _erase,
                onAbsent: () => _land(null),
                onNext: _next,
              )
            : sat && left > 0
            ? AppButton(
                marks.isEmpty
                    ? 'Enter marks for ${paper.classId}'
                    : 'Enter the last $left',
                wide: true,
                icon: Symbols.dialpad_rounded,
                onPressed: () => _select(
                  students
                      .firstWhere((s) => exams.mark(paper.id, s.id) == null)
                      .id,
                ),
              )
            : sat && !exam.published
            ? AllMarked(students.length)
            : null,
        children: [
          PaperPicker(
            papers: papers,
            paper: paper,
            isDone: (x) => _left(exams, x) == 0,
            onPick: _open,
          ),
          if (!sat)
            Padding(
              padding: const EdgeInsets.only(top: 36),
              child: EmptyState(
                title:
                    '${paper.classId} sits this ${context.fmt.dayInline(paper.startsAt)}',
                message:
                    'At ${context.fmt.time(paper.startsAt)} in ${paper.room}. '
                    'You can enter marks afterwards.',
                moment: .06,
              ),
            )
          else ...[
            MarksSummary(average: average, marked: marks.length, left: left),
            if (exam.published)
              Padding(
                padding: const EdgeInsets.only(top: 18),
                child: Note(
                  'Released. Students and parents can see these marks, so '
                  'changing one asks first.'
                  '${left > 0 ? ' A mark you add goes to them at once.' : ''}',
                  icon: Symbols.visibility_rounded,
                ),
              ),
            if (marks.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 26),
                child: MarkSpread(marks: marks, maxMarks: paper.maxMarks),
              ),
            Padding(
              padding: const EdgeInsets.only(top: 22),
              child: Column(
                children: [
                  for (final s in students)
                    MarkRow(
                      key: _rows.putIfAbsent(s.id, GlobalKey.new),
                      student: s,
                      mark: exams.mark(paper.id, s.id),
                      maxMarks: paper.maxMarks,
                      typing: s.id == _studentId ? _typed : null,
                      landing: s.id == _landedOn ? _landings : 0,
                      shake: _refused[s.id] ?? 0,
                      note: _note(attendance, paper, exams, s.id),
                      onTap: () => _tapRow(s, exam),
                    ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  /// Why a mark is missing, when the register says they were not in school.
  static String? _note(
    AttendanceStore attendance,
    ExamPaper paper,
    ExamStore exams,
    String studentId,
  ) {
    if (exams.mark(paper.id, studentId) != null) return null;
    return switch (attendance.markFor(studentId, paper.startsAt)) {
      AttendanceMark.absent || AttendanceMark.excused => 'Away that day',
      _ => null,
    };
  }

  Widget _nothing(List<ExamPaper> papers) => PageFrame(
    title: 'Gradebook',
    children: [
      papers.isEmpty
          ? const EmptyState(
              title: 'No papers yet',
              message: 'Exams for your classes appear here once they are set.',
              moment: 1.25,
            )
          : EmptyState(
              title: 'Not one of your papers',
              message: 'You can enter marks for the classes you teach.',
              action: 'Show my papers',
              onAction: () => setState(() => _paperId = _startWith()),
              moment: 1.25,
            ),
    ],
  );

  // Choosing -----------------------------------------------------------------

  void _open(ExamPaper paper) {
    _keepTyped();
    setState(() {
      _paperId = paper.id;
      _studentId = null;
      _typed = '';
      _problem = null;
    });
  }

  void _putAway() {
    _keepTyped();
    setState(() {
      _studentId = null;
      _typed = '';
      _problem = null;
    });
  }

  Future<void> _tapRow(Student s, Exam exam) async {
    if (s.id == _studentId) return _putAway();
    if (exam.published && _exams.mark(_paperId!, s.id) != null) {
      final go = await confirm(
        context,
        title: 'Change a released mark?',
        message:
            'Students and parents can already see ${exam.name}. '
            'The new mark for ${s.firstName} replaces it straight away.',
        action: 'Change the mark',
      );
      if (!go || !mounted) return;
    }
    _keepTyped();
    _select(s.id);
  }

  void _select(String studentId, {bool afterLanding = false}) {
    setState(() {
      _studentId = studentId;
      _typed = '';
      _problem = null;
    });
    // After this frame the keypad has taken its room, so the row can be put
    // where it is easy to see.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final row = _rows[studentId]?.currentContext;
      if (row == null || !row.mounted) return;
      // Lets a mark be seen landing before the list moves on.
      unawaited(
        Scrollable.ensureVisible(
          row,
          alignment: .4,
          duration: row.motion(afterLanding ? Motion.scene : Motion.slow),
          curve: afterLanding
              ? const Interval(.4, 1, curve: Motion.move)
              : Motion.enter,
        ),
      );
    });
  }

  // Typing -------------------------------------------------------------------

  ExamStore get _exams => context.read<ExamStore>();
  ExamPaper get _paper => _exams.paper(_paperId!);
  bool get _released => _exams.exam(_paper.examId).published;
  List<Student> get _students => _exams.sitting(_paper);

  void _type(String d) {
    final most = _paper.maxMarks;
    final next = _typed == '0' ? d : '$_typed$d';
    final value = int.parse(next);
    if (value > most) {
      Haptic.warn(context);
      setState(() {
        _refused.update(_studentId!, (n) => n + 1, ifAbsent: () => 1);
        _problem = 'The most is $most';
      });
      return;
    }
    setState(() {
      _typed = next;
      _problem = null;
    });
    // Another digit could not fit, so this one is finished.
    if (value * 10 > most) _land(value.toDouble());
  }

  /// Rubs out a digit or, with nothing typed, goes back one student.
  void _erase() {
    if (_typed.isNotEmpty) {
      setState(() {
        _typed = _typed.substring(0, _typed.length - 1);
        _problem = null;
      });
      return;
    }
    final students = _students;
    final at = students.indexWhere((s) => s.id == _studentId);
    if (at > 0 && !_released) _select(students[at - 1].id);
  }

  /// Down one, keeping whatever has been typed.
  void _next() => _typed.isEmpty
      ? _moveOn(hadMark: _exams.mark(_paperId!, _studentId!) != null)
      : _land(double.parse(_typed));

  void _land(double? mark) {
    final hadMark = _exams.mark(_paperId!, _studentId!) != null;
    _record(mark);
    _moveOn(hadMark: hadMark);
  }

  void _record(double? mark) {
    _exams.setMark(_paperId!, _studentId!, mark);
    if (mark == null) return;
    _landedOn = _studentId;
    _landings++;
  }

  /// A half-typed mark is on the page for all to see, so it counts.
  void _keepTyped() {
    if (_studentId != null && _typed.isNotEmpty) _record(double.parse(_typed));
  }

  /// Filling gaps goes to the next gap; going over marks already there goes to
  /// the next student. A released mark is changed one at a time.
  void _moveOn({required bool hadMark}) {
    final rest = _students.skipWhile((s) => s.id != _studentId).skip(1);
    final next = _released && hadMark
        ? null
        : rest
              .where((s) => hadMark || _exams.mark(_paperId!, s.id) == null)
              .firstOrNull;
    if (next != null) return _select(next.id, afterLanding: true);
    if (_left(_exams, _paper) == 0) Haptic.success(context);
    _typed = '';
    _putAway();
  }
}
