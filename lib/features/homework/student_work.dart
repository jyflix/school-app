import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../app/nav.dart';
import '../../core/core.dart';
import '../../data/data.dart';
import 'bits.dart';
import 'handed_in.dart';
import 'marked_sheet.dart';
import 'photo.dart';
import 'plane_flight.dart';
import 'sheet.dart';
import 'sheet_writing.dart';

/// One piece of homework, for the student it was set for and their parents:
/// the page to write on, the page on its way, or the page with its marks.
class StudentWork extends StatefulWidget {
  const StudentWork(this.homeworkId, {super.key});

  final String homeworkId;

  @override
  State<StudentWork> createState() => _StudentWorkState();
}

/// A picture of the page as it was handed in, and where it was on screen.
typedef _Sent = ({ui.Image page, Rect from, Rect window});

class _StudentWorkState extends State<StudentWork>
    with SingleTickerProviderStateMixin {
  final _scroll = ScrollController();
  final _focus = FocusNode();
  final _sheet = GlobalKey();
  final _button = GlobalKey();
  late final TextEditingController _text;

  /// Tried to hand in a page with nothing on it.
  bool _blank = false;
  int _refused = 0;
  String? _photoProblem;

  /// Set the moment it is handed in, until the plane has gone.
  bool _sending = false;
  bool _launched = false;
  _Sent? _sent;
  int _creases = 0;
  late final AnimationController _flight;

  @override
  void initState() {
    super.initState();
    _text = TextEditingController(
      text: context
          .read<HomeworkStore>()
          .submission(widget.homeworkId, context.read<SessionStore>().me.id)
          ?.text,
    );
    _flight = AnimationController(vsync: this, duration: PlaneFlight.duration)
      ..addListener(_onFlight)
      ..addStatusListener((s) {
        if (s.isCompleted) _landed();
      });
  }

  @override
  void dispose() {
    _flight.dispose();
    _sent?.page.dispose();
    _text.dispose();
    _focus.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _save(String text) {
    context.read<HomeworkStore>().saveDraft(
      widget.homeworkId,
      context.read<SessionStore>().me.id,
      text: text,
    );
    if (_blank && text.trim().isNotEmpty) setState(() => _blank = false);
  }

  Future<void> _addPhoto() async {
    _focus.unfocus();
    final (:photo, :problem) = await takePhoto(context);
    if (!mounted) return;
    if (photo != null) {
      context.read<HomeworkStore>().saveDraft(
        widget.homeworkId,
        context.read<SessionStore>().me.id,
        photo: photo,
      );
    }
    setState(() {
      _photoProblem = problem;
      if (photo != null) _blank = false;
    });
  }

  void _removePhoto() => context.read<HomeworkStore>().saveDraft(
    widget.homeworkId,
    context.read<SessionStore>().me.id,
    clearPhoto: true,
  );

  void _handIn(Homework homework) {
    final store = context.read<HomeworkStore>();
    final me = context.read<SessionStore>().me.id;
    // A second tap can arrive before the button has gone.
    if (_sending || !_isOpen(store.statusFor(homework, me))) return;
    final photo = store.submission(homework.id, me)?.photo;
    if (_text.text.trim().isEmpty && photo == null) {
      Haptic.warn(context);
      return setState(() {
        _blank = true;
        _refused++;
      });
    }
    _focus.unfocus();
    final travels = !context.calm;
    setState(() => _sending = travels);
    store.submit(homework.id, me, text: _text.text.trim(), photo: photo);
    if (!travels) return _scroll.jumpTo(0);
    // One frame from now the caret has gone and the page can be copied as it
    // looks.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _takeOff();
    });
  }

  void _takeOff() {
    final page = _sheet.currentContext?.findRenderObject();
    final from = rectOf(_sheet);
    if (page is! RenderRepaintBoundary || from == null) return _landed();
    final media = MediaQuery.of(context);
    setState(() {
      _launched = false;
      _creases = 0;
      _sent = (
        page: page.toImageSync(
          // A very long page would not fit in one picture at full sharpness.
          pixelRatio: math.min(
            media.devicePixelRatio,
            4000 / from.longestSide,
          ),
        ),
        from: from,
        window: Rect.fromLTRB(
          0,
          media.padding.top + 56,
          media.size.width,
          (rectOf(_button)?.top ?? media.size.height) - 13,
        ),
      );
    });
    _flight.forward(from: 0);
  }

  void _onFlight() {
    final t = _flight.value;
    if (_creases < PlaneFlight.creasesAt.length &&
        t >= PlaneFlight.creasesAt[_creases]) {
      _creases++;
      Haptic.tick(context);
    }
    if (_launched || t < PlaneFlight.launchesAt) return;
    Haptic.success(context);
    setState(() => _launched = true);
    // Everything behind the paper is hidden just now, so nobody sees the jump.
    _scroll.jumpTo(0);
  }

  void _landed() {
    final page = _sent?.page;
    setState(() {
      _sent = null;
      _sending = false;
    });
    page?.dispose();
  }

  static bool _isOpen(HomeworkStatus status) =>
      status == HomeworkStatus.todo || status == HomeworkStatus.overdue;

  @override
  Widget build(BuildContext context) {
    final store = context.watch<HomeworkStore>();
    final homework = store.find(widget.homeworkId);
    final student = homework == null ? null : studentFor(context, homework);
    if (homework == null || student == null) {
      return const GonePage(
        Feature.homework,
        title: 'That homework is gone',
        message: 'Everything set for you is under Homework.',
      );
    }
    // Late by itself while the page is open, without anyone touching it.
    context.select((SchoolClock c) => homework.dueOn.isBefore(c.now));
    final own = context.watch<SessionStore>().role == Role.student;
    final work = store.submission(homework.id, student.id);
    final status = store.statusFor(homework, student.id);
    // The answer waits behind the paper until the plane takes off.
    final folding = _sending && !_launched;
    final open = _isOpen(status) || folding;
    final teacher = context.watch<DirectoryStore>().nameOf(homework.teacherId);
    final subject = DirectoryStore.subject(homework.subjectId).name;

    return Stack(
      children: [
        PageFrame(
          title: homework.title,
          subtitle: own
              ? '$subject with $teacher'
              : '${student.firstName}, $subject with $teacher',
          controller: _scroll,
          bottom: open && own ? _handInBar(homework) : null,
          children: switch (status) {
            _ when open && own => [
              _Task(homework),
              Padding(
                padding: const EdgeInsets.only(top: 22),
                child: Visibility.maintain(
                  visible: _sent == null,
                  child: Shake(
                    trigger: _refused,
                    child: RepaintBoundary(
                      key: _sheet,
                      child: Sheet(
                        name: student.name,
                        date: context.fmt.shortDate(context.fmt.now),
                        child: SheetWriting(
                          controller: _text,
                          focus: _focus,
                          onChanged: _save,
                          photo: work?.photo,
                          onRemovePhoto: _removePhoto,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              _UnderPage(
                saved: store.isStarted(homework.id, student.id),
                hasPhoto: work?.photo != null,
                problem: _photoProblem,
                onPhoto: _addPhoto,
              ),
            ],
            HomeworkStatus.returned => [
              MarkedSheet(
                key: ValueKey(work!.id),
                work: work,
                points: homework.points,
                name: student.name,
                date: context.fmt.shortDate(work.submittedAt!),
                signature:
                    '$teacher, ${context.fmt.dayInline(work.returnedAt!)}',
              ),
              WordsLarge(work.text),
              _TaskAgain(homework),
            ],
            HomeworkStatus.submitted => [
              HandedIn(
                homework: homework,
                work: work!,
                student: student,
                own: own,
                fresh: _sending,
              ),
              SentCopy(work: work, student: student),
              _TaskAgain(homework),
            ],
            _ => [
              _Task(homework),
              _NotIn(
                student: student,
                started: store.isStarted(homework.id, student.id),
              ),
              const SizedBox.shrink(),
            ],
          },
        ),
        if (_sent case final sent?)
          Positioned.fill(
            child: PlaneFlight(
              animation: _flight,
              page: sent.page,
              from: sent.from,
              window: sent.window,
            ),
          ),
      ],
    );
  }

  Widget _handInBar(Homework homework) => Column(
    key: _button,
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Resize(
        child: _blank
            ? const Padding(
                padding: EdgeInsets.only(bottom: 10),
                child: ProblemLine(
                  'Your page is empty. Write something or add a photo first.',
                ),
              )
            : const SizedBox(width: double.infinity),
      ),
      AppButton(
        'Hand in',
        wide: true,
        icon: Symbols.send_rounded,
        onPressed: _sending ? null : () => _handIn(homework),
      ),
    ],
  );
}

/// What there is to do, before the page to do it on.
class _Task extends StatelessWidget {
  const _Task(this.homework);

  final Homework homework;

  @override
  Widget build(BuildContext context) {
    final late = homework.dueOn.isBefore(context.fmt.now);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TaskFacts(homework),
        if (late && context.read<SessionStore>().role == Role.student)
          const Padding(
            padding: EdgeInsets.only(top: 14),
            child: Note(
              'This is overdue. You can still hand it in.',
              icon: Symbols.error_rounded,
              tone: Tone.bad,
            ),
          ),
        const SizedBox(height: 16),
        Text(homework.brief, style: context.type.body),
      ],
    );
  }
}

/// The task again, below work that is already in.
class _TaskAgain extends StatelessWidget {
  const _TaskAgain(this.homework);

  final Homework homework;

  @override
  Widget build(BuildContext context) => Section(
    title: 'The task',
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TaskFacts(homework, settled: true),
        const SizedBox(height: 14),
        Text(homework.brief, style: context.type.body),
      ],
    ),
  );
}

/// Adding a photo, and word that nothing typed will be lost.
class _UnderPage extends StatelessWidget {
  const _UnderPage({
    required this.saved,
    required this.hasPhoto,
    required this.problem,
    required this.onPhoto,
  });

  final bool saved;
  final bool hasPhoto;
  final String? problem;
  final VoidCallback onPhoto;

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 14,
            runSpacing: 10,
            children: [
              AppButton(
                hasPhoto ? 'Change the photo' : 'Add a photo',
                small: true,
                kind: ButtonKind.soft,
                icon: Symbols.add_a_photo_rounded,
                onPressed: onPhoto,
              ),
              Swap(
                value: saved,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      saved ? Symbols.check_rounded : Symbols.edit_rounded,
                      size: 18,
                      color: p.inkFaint,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      saved ? 'Draft saved' : 'Saves as you write',
                      style: context.type.caption,
                    ),
                  ],
                ),
              ),
            ],
          ),
          Resize(
            child: problem == null
                ? const SizedBox(width: double.infinity)
                : Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: ProblemLine(problem!),
                  ),
          ),
        ],
      ),
    );
  }
}

/// What a parent sees before anything is handed in: the page, still empty.
/// They are told whether it was started, not what it says so far.
class _NotIn extends StatelessWidget {
  const _NotIn({required this.student, required this.started});

  final Student student;
  final bool started;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 22),
    child: Sheet(
      name: student.name,
      child: BlankPage(
        child: Text(
          started
              ? '${student.firstName} has started this, but has not handed '
                    'it in yet.'
              : '${student.firstName} has not started this.',
          style: context.type.heading,
          textAlign: TextAlign.center,
        ),
      ),
    ),
  );
}
