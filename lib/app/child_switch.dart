import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/core.dart';
import '../data/data.dart';

/// Lets a parent choose which child a page is about. Put it at the top of any
/// page that uses `session.focusStudent`; it shows nothing for students, or for
/// parents of one child.
class ChildSwitch extends StatelessWidget {
  const ChildSwitch({
    super.key,
    this.padding = const EdgeInsets.only(bottom: 16),
    this.among,
  });

  final EdgeInsets padding;

  /// The children to choose from, on a page that is not about all of them.
  final List<Student>? among;

  @override
  Widget build(BuildContext context) {
    final session = context.watch<SessionStore>();
    if (session.role != Role.parent) return const SizedBox.shrink();
    final children =
        among ?? context.watch<DirectoryStore>().childrenOf(session.me.id);
    if (children.length < 2) return const SizedBox.shrink();
    final focus = session.focusStudent.id;
    return Padding(
      padding: padding,
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final c in children)
            _ChildPill(
              c,
              selected: c.id == focus,
              onTap: () => session.pickChild(c.id),
            ),
        ],
      ),
    );
  }
}

class _ChildPill extends StatelessWidget {
  const _ChildPill(this.child, {required this.selected, required this.onTap});

  final Student child;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.colors;
    return Pressable(
      onTap: onTap,
      selected: selected,
      radius: 26,
      dip: .94,
      child: AnimatedContainer(
        duration: context.motion(Motion.base),
        curve: Motion.enter,
        padding: const EdgeInsetsDirectional.fromSTEB(5, 5, 16, 5),
        // An outline, so that the solid colour is left for what the page itself
        // asks.
        decoration: BoxDecoration(
          color: selected ? p.wash : p.surface,
          borderRadius: BorderRadius.circular(26),
          border: Border.all(
            color: selected ? p.accent : p.accent.withValues(alpha: 0),
            width: 2,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            ExcludeSemantics(child: Avatar(child, size: 36)),
            const SizedBox(width: 9),
            Text(
              child.firstName,
              style: context.type.label.copyWith(
                color: selected ? p.ink : p.inkSoft,
                fontSize: 15.5,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Works out which student a page is about, and whether this person may see
/// them.
///
/// Without a link it is the student themself, or the child a parent has picked.
/// News is about somebody: the student with an [id], or else a child [where] is
/// true of, such as one who takes a bus. A parent then sees that child,
/// whichever one is picked, and the rest of the app follows. Staff see any
/// student by [id].
class StudentScope extends StatefulWidget {
  const StudentScope({
    super.key,
    this.id,
    this.where,
    required this.title,
    required this.builder,
    this.otherwise,
  });

  final String? id;
  final bool Function(Student child)? where;

  /// The page title, for when there is nobody to show.
  final String title;
  final Widget Function(BuildContext context, Student student) builder;

  /// What to show when the link is about nobody this person may see. Left out,
  /// the page says that the student was not found.
  final WidgetBuilder? otherwise;

  @override
  State<StudentScope> createState() => _StudentScopeState();
}

class _StudentScopeState extends State<StudentScope> {
  /// Whether the rest of the app has followed the link. From then on the page
  /// is about whoever is picked.
  bool _followed = false;

  bool get _linked => !_followed && (widget.id != null || widget.where != null);

  @override
  void initState() {
    super.initState();
    if (!_linked) return;
    // The session cannot change while the page is being built.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final session = context.read<SessionStore>();
      if (session.role != Role.parent) return;
      final child = _student(session, context.read<DirectoryStore>());
      if (child == null) return;
      if (child.id != session.focusStudent.id) session.pickChild(child.id);
      setState(() => _followed = true);
    });
  }

  /// Null when it is about nobody this person may see.
  Student? _student(SessionStore session, DirectoryStore directory) {
    final me = session.me;
    if (me is Staff && _linked) {
      final found = directory.find(widget.id);
      return found is Student ? found : null;
    }
    final mine = switch (me) {
      Student _ => [session.focusStudent],
      Guardian _ => directory.childrenOf(me.id),
      Staff _ => directory.students,
    };
    if (mine.isEmpty) return null;
    final picked = session.focusStudent;
    if (!_linked) return picked;
    return mine.where((c) => c.id == widget.id).firstOrNull ??
        // Whoever is picked stays picked when it is true of them as well.
        [picked, ...mine].where(widget.where ?? (_) => false).firstOrNull;
  }

  @override
  Widget build(BuildContext context) {
    final student = _student(
      context.watch<SessionStore>(),
      context.watch<DirectoryStore>(),
    );
    if (student != null) return widget.builder(context, student);
    return widget.otherwise?.call(context) ??
        PageFrame(
          title: widget.title,
          children: const [
            EmptyState(
              title: 'Student not found',
              message: 'They may have left the school.',
              moment: 1.25,
            ),
          ],
        );
  }
}

/// Slides [child] over a little when the page turns to another [student], in
/// the direction of that child on the [ChildSwitch], so that it is plain whose
/// page it is now. It does nothing the first time.
class ChildSlide extends StatefulWidget {
  const ChildSlide(this.student, {super.key, required this.child});

  final Student student;
  final Widget child;

  @override
  State<ChildSlide> createState() => _ChildSlideState();
}

class _ChildSlideState extends State<ChildSlide>
    with SingleTickerProviderStateMixin {
  late final _controller = AnimationController(
    vsync: this,
    duration: Motion.base,
    value: 1,
  );

  /// The side it comes in from: 1 for a child further along, -1 for one before.
  int _side = 1;

  @override
  void didUpdateWidget(ChildSlide old) {
    super.didUpdateWidget(old);
    if (old.student.id == widget.student.id || context.calm) return;
    final me = context.read<SessionStore>().me;
    final order = [
      if (me is Guardian)
        for (final c in context.read<DirectoryStore>().childrenOf(me.id)) c.id,
    ];
    _side = order.indexOf(widget.student.id) < order.indexOf(old.student.id)
        ? -1
        : 1;
    _controller.forward(from: 0);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _controller,
    child: widget.child,
    builder: (context, child) {
      final t = Motion.enter.transform(_controller.value);
      return Opacity(
        // Never quite gone, or the page would blink.
        opacity: .4 + .6 * t,
        child: Transform.translate(
          offset: Offset(26 * (1 - t) * _side, 0),
          child: child,
        ),
      );
    },
  );
}

/// The [children] of a page with a [ChildSwitch]. Everything else on it is about
/// [student], and slides over when a parent picks another child. Staff have
/// nobody to pick, so for them [student] may be null.
List<Widget> slideToChild(Student? student, List<Widget> children) => [
  for (final c in children)
    student == null || c is ChildSwitch ? c : ChildSlide(student, child: c),
];
