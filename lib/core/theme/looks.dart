import 'package:material_symbols_icons/symbols.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/models/models.dart';
import 'palette.dart';

/// How each role introduces itself.
extension RoleLook on Role {
  String get label => switch (this) {
    Role.student => 'Student',
    Role.parent => 'Parent',
    Role.teacher => 'Teacher',
    Role.admin => 'Principal',
    Role.accountant => 'Accountant',
    Role.librarian => 'Librarian',
    Role.driver => 'Bus driver',
    Role.frontDesk => 'Front desk',
  };

  String get plural => switch (this) {
    Role.student => 'Students',
    Role.parent => 'Parents',
    Role.teacher => 'Teachers',
    Role.admin => 'Leadership',
    Role.accountant => 'Accounts',
    Role.librarian => 'Library',
    Role.driver => 'Drivers',
    Role.frontDesk => 'Front desk',
  };

  String get blurb => switch (this) {
    Role.student => 'Lessons, homework and a streak to keep.',
    Role.parent => 'Know how today is going, without asking twice.',
    Role.teacher => 'Registers, marking and lessons in one place.',
    Role.admin => 'The whole school at a glance.',
    Role.accountant => 'Fees in, spending out, everyone paid on time.',
    Role.librarian => 'Every book, and who has it.',
    Role.driver => 'Your route, your riders, one stop at a time.',
    Role.frontDesk => 'Who is in, who is out, who is waiting.',
  };

  IconData get icon => switch (this) {
    Role.student => Symbols.backpack_rounded,
    Role.parent => Symbols.family_restroom_rounded,
    Role.teacher => Symbols.co_present_rounded,
    Role.admin => Symbols.account_balance_rounded,
    Role.accountant => Symbols.payments_rounded,
    Role.librarian => Symbols.local_library_rounded,
    Role.driver => Symbols.directions_bus_rounded,
    Role.frontDesk => Symbols.concierge_rounded,
  };
}

/// Colour and icon for a subject. Always shown together with its name.
final class SubjectLook {
  const SubjectLook(this.color, this.icon);

  final Color color;
  final IconData icon;

  static SubjectLook of(String subjectId) => switch (subjectId) {
    'math' => const SubjectLook(Color(0xFF257DE0), Symbols.calculate_rounded),
    'english' => const SubjectLook(
      Color(0xFFD9487D),
      Symbols.edit_note_rounded,
    ),
    'science' => const SubjectLook(Color(0xFF1B9E4B), Symbols.science_rounded),
    'history' => const SubjectLook(
      Color(0xFFE0662B),
      Symbols.history_edu_rounded,
    ),
    'geography' => const SubjectLook(Color(0xFF0E8FA6), Symbols.public_rounded),
    'spanish' => const SubjectLook(
      Color(0xFFE0A100),
      Symbols.translate_rounded,
    ),
    'computing' => const SubjectLook(
      Color(0xFF6A4CE2),
      Symbols.terminal_rounded,
    ),
    'art' => const SubjectLook(Color(0xFFE0484A), Symbols.palette_rounded),
    'music' => const SubjectLook(Color(0xFF00A58A), Symbols.music_note_rounded),
    'pe' => const SubjectLook(
      Color(0xFF6E9B1C),
      Symbols.directions_run_rounded,
    ),
    'reading' => const SubjectLook(
      Color(0xFF6B7A99),
      Symbols.auto_stories_rounded,
    ),
    _ => const SubjectLook(Color(0xFF6B7A99), Symbols.school_rounded),
  };
}

/// House colours, for the house race.
extension HouseLook on House {
  Color get color => switch (this) {
    House.aurora => const Color(0xFF00A58A),
    House.comet => const Color(0xFFE0662B),
    House.zenith => const Color(0xFF257DE0),
    House.solstice => const Color(0xFFE0A100),
  };

  IconData get icon => switch (this) {
    House.aurora => Symbols.waves_rounded,
    House.comet => Symbols.rocket_launch_rounded,
    House.zenith => Symbols.change_history_rounded,
    House.solstice => Symbols.flare_rounded,
  };
}

/// Icons for notifications.
extension AlertLook on AlertKind {
  IconData get icon => switch (this) {
    AlertKind.homework => Symbols.assignment_rounded,
    AlertKind.grade => Symbols.ink_pen_rounded,
    AlertKind.attendance => Symbols.how_to_reg_rounded,
    AlertKind.fee => Symbols.payments_rounded,
    AlertKind.bus => Symbols.directions_bus_rounded,
    AlertKind.library => Symbols.auto_stories_rounded,
    AlertKind.message => Symbols.chat_bubble_rounded,
    AlertKind.notice => Symbols.campaign_rounded,
    AlertKind.leave => Symbols.event_busy_rounded,
    AlertKind.event => Symbols.event_rounded,
    AlertKind.merit => Symbols.star_rounded,
    AlertKind.visitor => Symbols.badge_rounded,
    AlertKind.health => Symbols.medical_services_rounded,
    AlertKind.help => Symbols.help_rounded,
    AlertKind.urgent => Symbols.emergency_rounded,
  };
}

/// How a register mark reads.
extension MarkLook on AttendanceMark {
  String get label => switch (this) {
    AttendanceMark.present => 'Present',
    AttendanceMark.late => 'Late',
    AttendanceMark.absent => 'Absent',
    AttendanceMark.excused => 'Excused',
  };

  IconData get icon => switch (this) {
    AttendanceMark.present => Symbols.check_circle_rounded,
    AttendanceMark.late => Symbols.schedule_rounded,
    AttendanceMark.absent => Symbols.cancel_rounded,
    AttendanceMark.excused => Symbols.event_busy_rounded,
  };

  /// The mark's own colour, always shown with [icon] or [label].
  Color colorIn(Palette p) => switch (this) {
    AttendanceMark.present => p.good,
    AttendanceMark.late => p.warn,
    AttendanceMark.absent => p.bad,
    AttendanceMark.excused => p.inkFaint,
  };
}
