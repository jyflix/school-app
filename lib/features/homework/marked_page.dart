import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../app/nav.dart';
import '../../app/on_time.dart';
import '../../core/core.dart';
import '../../data/data.dart';
import 'bits.dart';
import 'marked_sheet.dart';
import 'marking_page.dart';
import 'set_detail.dart';
import 'sheet.dart';

/// Where a link to marking leads: the pages still to mark, or one that already
/// has its marks. Before anything is in, it is the homework itself, with who
/// to wait for. [link] is a homework, or `homework/student`.
class MarkingLink extends StatefulWidget {
  const MarkingLink(this.link, {super.key});

  final String link;

  @override
  State<MarkingLink> createState() => _MarkingLinkState();
}

class _MarkingLinkState extends State<MarkingLink> {
  late final String _homeworkId = widget.link.split('/').first;
  late final String? _studentId = widget.link.split('/').elementAtOrNull(1);

  /// Settled once, on the way in. Marking a page must not swap the desk for
  /// the finished page halfway through.
  late final bool _marked =
      _studentId != null &&
      context
              .read<HomeworkStore>()
              .submission(_homeworkId, _studentId)
              ?.state ==
          SubmissionState.returned;
  late final bool _early = context
      .read<HomeworkStore>()
      .submissionsFor(_homeworkId)
      .isEmpty;

  @override
  Widget build(BuildContext context) {
    context
      ..watch<DirectoryStore>()
      ..watch<TimetableStore>();
    final store = context.watch<HomeworkStore>();
    final homework = store.find(_homeworkId);
    final me = context.watch<SessionStore>().me;
    if (homework == null || store.teacherOf(homework) != me.id) {
      return const GonePage(
        Feature.marking,
        title: 'That homework is gone',
        message: 'Everything waiting for your marks is under Marking.',
      );
    }
    if (_early) return SetDetail(_homeworkId);
    return _marked
        ? _MarkedPage(homework: homework, studentId: _studentId!)
        : MarkingPage(_homeworkId, first: _studentId);
  }
}

/// One student's marked page, for the teacher to look back at.
class _MarkedPage extends StatelessWidget {
  const _MarkedPage({required this.homework, required this.studentId});

  final Homework homework;
  final String studentId;

  @override
  Widget build(BuildContext context) {
    final directory = context.watch<DirectoryStore>();
    final store = context.watch<HomeworkStore>();
    watchMinute(context);
    final work = store.submission(homework.id, studentId)!;
    final name = directory.nameOf(studentId);
    return PageFrame(
      title: name,
      subtitle: '${homework.title}, ${homework.classId}',
      bottom: AppButton(
        'Change the marks',
        wide: true,
        kind: ButtonKind.soft,
        icon: Symbols.stylus_note_rounded,
        onPressed: () => context.push(
          MarkingPage.change(homework.id, studentId),
          name: Feature.marking.name,
        ),
      ),
      children: [
        MarkedSheet(
          homework: homework,
          work: work,
          name: name,
          signature:
              '${directory.nameOf(store.markerOf(work))}, '
              '${context.fmt.dayInline(work.returnedAt!)}',
          play: false,
          replay: false,
        ),
        WordsLarge(work.text),
        TheTask(homework),
      ],
    );
  }
}
