import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../app/nav.dart';
import '../../core/core.dart';
import '../../data/data.dart';
import 'pin.dart';

/// Everything besides exams, each as a small picture of the thing itself with
/// one true sentence beside it.
class OverviewFacts extends StatelessWidget {
  const OverviewFacts(this.student, {super.key});

  final Student student;

  @override
  Widget build(BuildContext context) {
    final type = context.type;
    final attendance = context.watch<AttendanceStore>();
    final homework = context.watch<HomeworkStore>();
    context
      ..watch<LearningStore>()
      ..watch<LibraryStore>()
      ..watch<CommunityStore>();
    final store = context.watch<RecognitionStore>();
    final term = attendance.summary(student.id);
    final streak = attendance.streak(student.id);
    final sheets = _sheets(homework);
    final onTime = sheets.where((s) => s == _Sheet.onTime).length;
    final open = homework.openFor(student.id).length;
    final points = store.pointsOf(student.id);
    final badges = store.badgesFor(student.id);
    final earned = badges.where((b) => b.earned).toList();
    final place =
        1 + store.houseRace.indexWhere((s) => s.house == student.house);
    return Section(
      title: 'This term',
      child: Rows(
        children: [
          _Fact(
            picture: term.days == 0
                ? const IconMark(Symbols.how_to_reg_rounded, quiet: true)
                : SunMeter(term.rate, width: 88),
            title: term.days == 0
                ? 'No registers yet'
                : 'In school ${Fmt.percent(term.rate)} of days',
            detail: switch (streak) {
              _ when term.days == 0 => 'The first is on your next school day',
              0 => 'Late or away on the last school day',
              1 => 'On time on the last school day',
              _ => 'On time $streak days in a row',
            },
            onTap: () => context.open(Feature.attendance),
          ),
          _Fact(
            picture: sheets.isEmpty
                ? const IconMark(Symbols.assignment_rounded, quiet: true)
                : _Fan(sheets),
            title: sheets.isEmpty
                ? 'No homework due yet'
                : '$onTime of ${sheets.length} handed in on time',
            detail: open == 0 ? 'Nothing left to do' : '$open still to do',
            onTap: () => context.open(Feature.homework),
          ),
          _Fact(
            picture: Text(
              '$points',
              textScaler: TextScaler.noScaling,
              style: type.figure,
            ),
            title: points == 1 ? 'Merit point' : 'Merit points',
            detail:
                '${student.house.label} is ${_place(place)} in the house '
                'race',
            onTap: () => context.open(Feature.houses),
          ),
          _Fact(
            picture: earned.isEmpty
                ? Pin(
                    badges.first.id,
                    size: 54,
                    progress: math.min(badges.first.progress, .99),
                  )
                : _Pins([for (final b in earned.take(3)) b.id]),
            title: '${earned.length} of ${badges.length} badges',
            detail: earned.length == badges.length
                ? 'Every one of them'
                : 'Nearest: ${badges[earned.length].name}',
            onTap: () => context.open(Feature.achievements),
          ),
        ],
      ),
    );
  }

  static String _place(int n) => switch (n) {
    1 => 'first',
    2 => 'second',
    3 => 'third',
    _ => 'fourth',
  };

  /// What became of each piece of homework that was handed in or is overdue,
  /// oldest first.
  List<_Sheet> _sheets(HomeworkStore homework) => [
    for (final h in homework.forStudent(student.id))
      if (homework.submission(h.id, student.id)?.submittedAt case final at?)
        at.isAfter(h.dueOn) ? _Sheet.late : _Sheet.onTime
      else if (homework.statusFor(h, student.id) == HomeworkStatus.overdue)
        _Sheet.missing,
  ];
}

class _Fact extends StatelessWidget {
  const _Fact({
    required this.picture,
    required this.title,
    required this.detail,
    required this.onTap,
  });

  final Widget picture;
  final String title;
  final String detail;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Pressable(
    onTap: onTap,
    dip: .985,
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: 13),
      child: Row(
        children: [
          SizedBox(
            width: 96,
            height: 56,
            child: ExcludeSemantics(child: Center(child: picture)),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: context.type.row),
                const SizedBox(height: 1),
                Text(detail, style: context.type.small),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Icon(
            Symbols.chevron_right_rounded,
            size: 22,
            color: context.colors.inkFaint,
          ),
        ],
      ),
    ),
  );
}

/// Three pins, one over the edge of the next.
class _Pins extends StatelessWidget {
  const _Pins(this.ids);

  final List<String> ids;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: 44 + 25.0 * (ids.length - 1),
    child: Stack(
      alignment: Alignment.center,
      children: [
        for (final (i, id) in ids.indexed)
          Positioned(left: i * 25, child: Pin(id, size: 44)),
      ],
    ),
  );
}

enum _Sheet { onTime, late, missing }

/// Homework as sheets of paper held like a hand of cards.
class _Fan extends StatelessWidget {
  const _Fan(this.sheets);

  final List<_Sheet> sheets;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween: Tween(begin: 0, end: 1),
    duration: context.motion(Motion.scene),
    curve: Motion.pop,
    builder: (context, open, _) => CustomPaint(
      size: const Size(96, 56),
      painter: _FanPainter(
        // Only the latest few fit in the hand.
        sheets.length > 6 ? sheets.sublist(sheets.length - 6) : sheets,
        open: open,
        p: context.colors,
      ),
    ),
  );
}

class _FanPainter extends CustomPainter {
  const _FanPainter(this.sheets, {required this.open, required this.p});

  final List<_Sheet> sheets;
  final double open;
  final Palette p;

  @override
  void paint(Canvas canvas, Size size) {
    const page = Size(28, 37);
    final n = sheets.length;
    final spread = math.min(.26, 1.1 / math.max(1, n)) * open;
    // Held from a point well below the pages.
    final hold = Offset(size.width / 2, size.height + 48);
    for (final (i, s) in sheets.indexed) {
      final (color, icon) = switch (s) {
        _Sheet.onTime => (p.goodText, Symbols.check_rounded),
        _Sheet.late => (p.warnText, Symbols.schedule_rounded),
        _Sheet.missing => (p.badText, Symbols.close_rounded),
      };
      canvas
        ..save()
        ..translate(hold.dx, hold.dy)
        ..rotate((i - (n - 1) / 2) * spread)
        ..translate(-page.width / 2, -size.height - 40);
      final sheet = RRect.fromRectAndRadius(
        Offset.zero & page,
        const Radius.circular(3.5),
      );
      canvas
        ..drawRRect(sheet, Paint()..color = p.raised)
        ..drawRRect(
          sheet,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.5
            ..color = p.inkFaint,
        );
      final glyph = TextPainter(
        textDirection: TextDirection.ltr,
        text: TextSpan(
          text: String.fromCharCode(icon.codePoint),
          style: TextStyle(
            fontFamily: icon.fontFamily,
            package: icon.fontPackage,
            fontSize: 18,
            height: 1,
            color: color,
            fontVariations: const [FontVariation('wght', 700)],
          ),
        ),
      )..layout();
      glyph
        ..paint(
          canvas,
          page.center(Offset.zero) - glyph.size.center(Offset.zero),
        )
        ..dispose();
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_FanPainter old) =>
      old.open != open || old.sheets != sheets || old.p != p;
}
