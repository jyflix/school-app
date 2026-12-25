import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../app/child_switch.dart';
import '../../app/on_time.dart';
import '../../core/core.dart';
import '../../data/data.dart';
import 'bits.dart';
import 'handed_in.dart';
import 'marked_sheet.dart';
import 'photo.dart';
import 'photo_view.dart';
import 'plane_flight.dart';
import 'sheet.dart';
import 'sheet_writing.dart';

/// One piece of homework, for the student it was set for and their parents:
/// the page to write on, the page on its way, or the page with its marks.
class StudentWork extends StatefulWidget {
  const StudentWork({
    super.key,
    required this.homework,
    required this.student,
    required this.copies,
  });

  final Homework homework;
  final Student student;

  /// Everyone whose copy a parent could read here instead.
  final List<Student> copies;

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

  String get _homeworkId => widget.homework.id;

  /// Why it was not handed in, or why there is no photo.
  String? _problem;
  int _refused = 0;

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
          .submission(_homeworkId, context.read<SessionStore>().me.id)
          ?.text,
    );
    _fetchPhoto();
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
      _homeworkId,
      context.read<SessionStore>().me.id,
      text: text,
    );
    if (_problem != null && text.trim().isNotEmpty) {
      setState(() => _problem = null);
    }
  }

  Future<void> _addPhoto() async {
    _focus.unfocus();
    final store = context.read<HomeworkStore>();
    final me = context.read<SessionStore>().me.id;
    store.awaitPhoto(_homeworkId, me);
    final (:photo, :problem) = await takePhoto(context);
    store.photoCame(photo);
    if (!mounted) return;
    if (problem != null) Haptic.warn(context);
    setState(() => _problem = problem);
  }

  /// The camera can take so much room that Android closes the app. The photo
  /// is then put on the page it was for, once that is open again.
  Future<void> _fetchPhoto() async {
    final store = context.read<HomeworkStore>();
    if (store.awaitsPhoto(_homeworkId, context.read<SessionStore>().me.id)) {
      store.photoCame(await photoLeftBehind());
    }
  }

  void _removePhoto() => context.read<HomeworkStore>().saveDraft(
    _homeworkId,
    context.read<SessionStore>().me.id,
    clearPhoto: true,
  );

  void _handIn() {
    final homework = widget.homework;
    final store = context.read<HomeworkStore>();
    final me = context.read<SessionStore>().me.id;
    // A second tap can arrive before the button has gone.
    if (_sending || !_isOpen(store.statusFor(homework, me))) return;
    final photo = store.submission(homework.id, me)?.photo;
    if (_text.text.trim().isEmpty && photo == null) {
      Haptic.warn(context);
      return setState(() {
        _problem = 'Your page is empty. Write something or add a photo first.';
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
    final size = MediaQuery.sizeOf(context);
    final sharpness = MediaQuery.devicePixelRatioOf(context);
    final top = MediaQuery.paddingOf(context).top;
    setState(() {
      _launched = false;
      _creases = 0;
      _sent = (
        page: page.toImageSync(
          // A very long page would not fit in one picture at full sharpness.
          pixelRatio: math.min(sharpness, 4000 / from.longestSide),
        ),
        from: from,
        window: Rect.fromLTRB(
          0,
          top + 56,
          size.width,
          (rectOf(_button)?.top ?? size.height) - 13,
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

  /// Remembers that they have opened this page the way it is now, and so read
  /// the news about it. A parent may have turned to it from another child's. A
  /// store cannot change while a page is being built, so it does that right
  /// after.
  void _remember(String personId) {
    final store = context.read<HomeworkStore>();
    final inbox = context.read<InboxStore>();
    final student = widget.student.id;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      store.markSeen(_homeworkId, student, personId);
      inbox.markAbout(personId, 'homework:$_homeworkId/$student');
    });
  }

  @override
  Widget build(BuildContext context) {
    final homework = widget.homework;
    final student = widget.student;
    final store = context.watch<HomeworkStore>();
    watchMinute(context);
    final session = context.watch<SessionStore>();
    final own = session.role == Role.student;
    _remember(session.me.id);
    final work = store.submission(homework.id, student.id);
    final status = store.statusFor(homework, student.id);
    // The answer waits behind the paper until the plane takes off.
    final folding = _sending && !_launched;
    final open = _isOpen(status) || folding;
    final directory = context.watch<DirectoryStore>();
    context.watch<TimetableStore>();
    final teacher = directory.find(store.teacherOf(homework));
    final subject = DirectoryStore.subject(homework.subjectId).name;

    return Stack(
      children: [
        PageFrame(
          title: homework.title,
          subtitle: [
            teacher == null ? subject : '$subject with ${teacher.displayName}',
            if (!own) 'for ${student.firstName}',
          ].join(', '),
          actions: [
            if (own && open)
              _Saved(on: !_sending && store.isStarted(homework.id, student.id)),
          ],
          controller: _scroll,
          bottom: open && own ? _handInBar() : null,
          children: slideToChild(student, [
            ChildSwitch(among: widget.copies),
            ...switch (status) {
              _ when open && own => [
                TaskAhead(homework),
                Padding(
                  padding: const EdgeInsets.only(top: 22),
                  child: SheetWidth(
                    child: Visibility.maintain(
                      visible: _sent == null,
                      child: Shake(
                        trigger: _refused,
                        child: RepaintBoundary(
                          key: _sheet,
                          child: Sheet(
                            name: student.name,
                            day: context.fmt.now,
                            child: _writing(work?.photo),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                // An empty page asks for a photo on the page itself.
                if (store.isStarted(homework.id, student.id))
                  UnderSheet(
                    child: AppButton(
                      work?.photo == null ? 'Add a photo' : 'Change the photo',
                      small: true,
                      kind: ButtonKind.soft,
                      icon: Symbols.add_a_photo_rounded,
                      onPressed: _sending ? null : _addPhoto,
                    ),
                  )
                else
                  const SizedBox.shrink(),
              ],
              HomeworkStatus.returned => [
                MarkedSheet(
                  // Other marks are another sheet, which plays from the start.
                  key: ObjectKey(work),
                  homework: homework,
                  work: work!,
                  name: student.name,
                  signature:
                      '${directory.nameOf(store.markerOf(work))}, '
                      '${context.fmt.dayInline(work.returnedAt!)}',
                  play: !store.hasSeen(homework.id, student.id, session.me.id),
                ),
                WordsLarge(work.text),
                TheTask(homework),
              ],
              HomeworkStatus.submitted => [
                HandedIn(
                  homework: homework,
                  work: work!,
                  student: student,
                  teacher: teacher,
                  own: own,
                  fresh: _sending,
                ),
                SentCopy(
                  key: ValueKey(work.id),
                  homework: homework,
                  work: work,
                  student: student,
                ),
                TheTask(homework),
              ],
              _ => [
                TaskAhead(homework),
                _NotIn(
                  student: student,
                  started: store.isStarted(homework.id, student.id),
                ),
                const SizedBox.shrink(),
              ],
            },
          ]),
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

  /// Once handed in, the page takes no more touches and shows nothing but what
  /// is on the paper.
  Widget _writing(WorkPhoto? photo) => IgnorePointer(
    ignoring: _sending,
    child: SheetWriting(
      controller: _text,
      focus: _focus,
      onChanged: _save,
      photo: photo,
      onAddPhoto: _addPhoto,
      onRemovePhoto: _sending ? null : _removePhoto,
      onViewPhoto: _sending || photo == null
          ? null
          : () => viewPhoto(context, photo, name: widget.student.name),
    ),
  );

  Widget _handInBar() => Column(
    key: _button,
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Resize(
        child: _problem == null
            ? const SizedBox(width: double.infinity)
            : Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: ProblemLine(_problem!),
              ),
      ),
      AppButton(
        'Hand in',
        wide: true,
        icon: Symbols.send_rounded,
        onPressed: _sending ? null : _handIn,
      ),
    ],
  );
}

/// Quiet word that nothing typed will be lost.
class _Saved extends StatelessWidget {
  const _Saved({required this.on});

  final bool on;

  @override
  Widget build(BuildContext context) => Swap(
    value: on,
    alignment: AlignmentDirectional.centerEnd,
    child: !on
        ? const SizedBox.shrink()
        : Padding(
            padding: const EdgeInsetsDirectional.only(start: 8, end: 12),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              spacing: 5,
              children: [
                Icon(
                  Symbols.check_rounded,
                  size: 18,
                  color: context.colors.inkFaint,
                ),
                Text('Draft saved', style: context.type.caption),
              ],
            ),
          ),
  );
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
