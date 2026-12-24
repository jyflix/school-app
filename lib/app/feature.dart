import 'package:material_symbols_icons/symbols.dart';
import 'package:material_ui/material_ui.dart';

import '../data/models/people.dart';

const _all = {...Role.values};
const _staff = {
  Role.teacher,
  Role.admin,
  Role.accountant,
  Role.librarian,
  Role.driver,
  Role.frontDesk,
};
const _home = {Role.student, Role.parent};
const _school = {Role.student, Role.parent, Role.teacher, Role.admin};

/// How features are grouped on the More page.
enum FeatureGroup {
  day('School day'),
  learning('Learning'),
  growing('Growing'),
  care('Family and care'),
  money('Money'),
  services('Library, bus and lunch'),
  office('School office'),
  community('Community'),
  you('You');

  const FeatureGroup(this.title);
  final String title;
}

/// Everything the app can do, and who can do it.
///
/// Notification links use these names, so renaming one breaks saved links.
enum Feature {
  today('Today', Symbols.wb_sunny_rounded, FeatureGroup.day, _all),
  timetable(
    'Timetable',
    Symbols.calendar_view_week_rounded,
    FeatureGroup.day,
    _school,
    'lessons week periods schedule rooms',
  ),
  attendance(
    'Attendance',
    Symbols.event_available_rounded,
    FeatureGroup.day,
    _school,
    'absent late present days off',
  ),
  register(
    'Take the register',
    Symbols.how_to_reg_rounded,
    FeatureGroup.day,
    {Role.teacher},
    'attendance roll call absent late',
  ),
  exams(
    'Exams',
    Symbols.edit_document_rounded,
    FeatureGroup.day,
    _school,
    'tests papers dates results schedule',
  ),
  reportCard(
    'Report card',
    Symbols.workspace_premium_rounded,
    FeatureGroup.day,
    _home,
    'marks grades results pdf',
  ),
  calendar(
    'Calendar',
    Symbols.calendar_month_rounded,
    FeatureGroup.day,
    _all,
    'events holidays trips dates',
  ),
  planner(
    'To-do list',
    Symbols.checklist_rounded,
    FeatureGroup.day,
    _all,
    'tasks reminders planner',
  ),
  cover(
    'Cover lessons',
    Symbols.swap_horiz_rounded,
    FeatureGroup.day,
    {Role.teacher, Role.admin},
    'substitute replacement absent teacher',
  ),
  leave(
    'Time off',
    Symbols.beach_access_rounded,
    FeatureGroup.day,
    {Role.parent, ..._staff},
    'leave absence sick holiday request',
  ),
  approvals(
    'Approvals',
    Symbols.approval_rounded,
    FeatureGroup.day,
    {Role.teacher, Role.admin},
    'leave requests approve decline',
  ),

  learn('Learn', Symbols.school_rounded, FeatureGroup.learning, {Role.student}),
  classes(
    'Classes',
    Symbols.groups_rounded,
    FeatureGroup.learning,
    {Role.teacher},
    'students groups',
  ),
  homework(
    'Homework',
    Symbols.assignment_rounded,
    FeatureGroup.learning,
    {Role.student, Role.parent, Role.teacher},
    'assignments due hand in submit set',
  ),
  marking(
    'Marking',
    Symbols.stylus_note_rounded,
    FeatureGroup.learning,
    {Role.teacher},
    'grade feedback submissions red pen',
  ),
  gradebook(
    'Gradebook',
    Symbols.grid_on_rounded,
    FeatureGroup.learning,
    {Role.teacher},
    'marks scores exams results enter',
  ),
  quizzes(
    'Quizzes',
    Symbols.quiz_rounded,
    FeatureGroup.learning,
    {Role.student, Role.teacher},
    'test questions practice',
  ),
  flashcards(
    'Flashcards',
    Symbols.style_rounded,
    FeatureGroup.learning,
    {Role.student},
    'revision memory decks cards',
  ),
  notes(
    'Notes',
    Symbols.description_rounded,
    FeatureGroup.learning,
    {Role.student},
    'reading revision study material',
  ),
  syllabus(
    'Syllabus',
    Symbols.route_rounded,
    FeatureGroup.learning,
    {Role.student, Role.parent, Role.teacher},
    'topics units course progress',
  ),
  focus(
    'Focus timer',
    Symbols.hourglass_top_rounded,
    FeatureGroup.learning,
    {Role.student},
    'study pomodoro concentrate',
  ),
  questions(
    'Ask a teacher',
    Symbols.contact_support_rounded,
    FeatureGroup.learning,
    {Role.student, Role.teacher},
    'doubts help questions answers',
  ),

  progress(
    'Progress',
    Symbols.trending_up_rounded,
    FeatureGroup.growing,
    {Role.student},
  ),
  achievements(
    'Badges',
    Symbols.military_tech_rounded,
    FeatureGroup.growing,
    _home,
    'achievements awards merits points',
  ),
  houses(
    'House race',
    Symbols.flag_rounded,
    FeatureGroup.growing,
    _school,
    'points leaderboard aurora comet zenith solstice',
  ),
  merits(
    'Give merits',
    Symbols.star_rounded,
    FeatureGroup.growing,
    {Role.teacher, Role.admin},
    'reward points praise behaviour',
  ),
  mood(
    'How I feel',
    Symbols.sentiment_satisfied_rounded,
    FeatureGroup.growing,
    {Role.student},
    'mood wellbeing feelings check-in',
  ),

  child('Child', Symbols.face_rounded, FeatureGroup.care, {Role.parent}),
  gatePass(
    'Leave early',
    Symbols.door_open_rounded,
    FeatureGroup.care,
    _home,
    'gate pass pick up collect',
  ),
  meetings(
    'Meetings',
    Symbols.handshake_rounded,
    FeatureGroup.care,
    {Role.parent, Role.teacher},
    'parents evening book teacher slot',
  ),
  consents(
    'Permission slips',
    Symbols.signature_rounded,
    FeatureGroup.care,
    {Role.parent, Role.teacher, Role.admin},
    'consent forms trip sign',
  ),
  health(
    'Health',
    Symbols.medical_services_rounded,
    FeatureGroup.care,
    {Role.student, Role.parent, Role.frontDesk},
    'sick bay nurse allergies medical',
  ),
  studentProfile(
    'Student profile',
    Symbols.account_box_rounded,
    FeatureGroup.care,
    {},
  ),

  fees(
    'Fees',
    Symbols.payments_rounded,
    FeatureGroup.money,
    {Role.parent},
    'pay invoices receipts bills',
  ),
  invoices(
    'Fees',
    Symbols.receipt_long_rounded,
    FeatureGroup.money,
    {Role.accountant},
    'invoices bills payments collect overdue',
  ),
  spending(
    'Spending',
    Symbols.shopping_bag_rounded,
    FeatureGroup.money,
    {Role.accountant, Role.admin},
    'expenses costs vendors bills',
  ),
  payroll(
    'Payroll',
    Symbols.account_balance_wallet_rounded,
    FeatureGroup.money,
    {Role.accountant, Role.admin},
    'salaries wages pay staff',
  ),
  payslips(
    'Payslips',
    Symbols.request_quote_rounded,
    FeatureGroup.money,
    _staff,
    'salary pay wages',
  ),
  financeReport(
    'Money report',
    Symbols.bar_chart_rounded,
    FeatureGroup.money,
    {Role.accountant, Role.admin},
    'income spending report chart',
  ),

  books(
    'Books',
    Symbols.menu_book_rounded,
    FeatureGroup.services,
    {Role.librarian},
    'catalogue shelves add',
  ),
  desk(
    'Desk',
    Symbols.barcode_scanner_rounded,
    FeatureGroup.services,
    {Role.librarian},
    'issue return lend borrow',
  ),
  library(
    'Library',
    Symbols.local_library_rounded,
    FeatureGroup.services,
    {Role.student, Role.teacher},
    'books borrow reading renew',
  ),
  reservations(
    'Reserved books',
    Symbols.bookmark_rounded,
    FeatureGroup.services,
    {Role.student, Role.teacher, Role.librarian},
    'holds queue waiting',
  ),
  overdue(
    'Overdue books',
    Symbols.running_with_errors_rounded,
    FeatureGroup.services,
    {Role.librarian},
    'late fines remind',
  ),
  bus(
    'School bus',
    Symbols.directions_bus_rounded,
    FeatureGroup.services,
    _home,
    'transport live map stop route driver',
  ),
  transport(
    'Bus routes',
    Symbols.map_rounded,
    FeatureGroup.services,
    {Role.admin, Role.frontDesk},
    'transport buses drivers live',
  ),
  trip(
    'Trip',
    Symbols.directions_bus_rounded,
    FeatureGroup.services,
    {Role.driver},
  ),
  riders('Riders', Symbols.groups_rounded, FeatureGroup.services, {Role.driver}),
  vehicleCheck(
    'Bus check',
    Symbols.car_repair_rounded,
    FeatureGroup.services,
    {Role.driver},
    'inspection tyres lights fuel safety',
  ),
  canteen(
    'Lunch',
    Symbols.lunch_dining_rounded,
    FeatureGroup.services,
    {Role.student, Role.parent, Role.frontDesk, Role.admin},
    'canteen menu food order wallet kitchen',
  ),

  people(
    'People',
    Symbols.group_rounded,
    FeatureGroup.office,
    {Role.admin},
    'students staff enrol hire',
  ),
  insights(
    'Insights',
    Symbols.monitoring_rounded,
    FeatureGroup.office,
    {Role.admin},
    'analytics statistics charts',
  ),
  visitors(
    'Visitors',
    Symbols.badge_rounded,
    FeatureGroup.office,
    {Role.frontDesk, Role.admin},
    'sign in guests reception',
  ),
  passes(
    'Passes',
    Symbols.key_rounded,
    FeatureGroup.office,
    {Role.frontDesk},
    'gate pass release code pick up',
  ),
  lateLog(
    'Late arrivals',
    Symbols.alarm_rounded,
    FeatureGroup.office,
    {Role.frontDesk, Role.admin},
    'late sign in register',
  ),
  admissions(
    'Admissions',
    Symbols.person_add_rounded,
    FeatureGroup.office,
    {Role.admin, Role.frontDesk},
    'applicants enquiries enrol new students',
  ),
  helpdesk(
    'Helpdesk',
    Symbols.build_rounded,
    FeatureGroup.office,
    _staff,
    'tickets repairs broken it support',
  ),
  school(
    'School details',
    Symbols.domain_rounded,
    FeatureGroup.office,
    {Role.admin},
    'settings name address classes subjects',
  ),

  chat(
    'Chat',
    Symbols.forum_rounded,
    FeatureGroup.community,
    _all,
    'messages talk',
  ),
  notices(
    'Noticeboard',
    Symbols.campaign_rounded,
    FeatureGroup.community,
    _all,
    'announcements news circulars',
  ),
  polls(
    'Polls',
    Symbols.how_to_vote_rounded,
    FeatureGroup.community,
    _all,
    'vote survey',
  ),
  clubs(
    'Clubs',
    Symbols.sports_soccer_rounded,
    FeatureGroup.community,
    _school,
    'activities after school join',
  ),
  lostFound(
    'Lost and found',
    Symbols.search_check_rounded,
    FeatureGroup.community,
    _all,
    'missing items claim',
  ),
  directory(
    'Who is who',
    Symbols.contacts_rounded,
    FeatureGroup.community,
    _all,
    'people contacts phone staff directory',
  ),

  more('More', Symbols.menu_rounded, FeatureGroup.you, _all),
  inbox(
    'Notifications',
    Symbols.notifications_rounded,
    FeatureGroup.you,
    _all,
    'alerts inbox',
  ),
  idCard(
    'ID card',
    Symbols.id_card_rounded,
    FeatureGroup.you,
    _all,
    'qr barcode identity',
  ),
  profile(
    'Profile',
    Symbols.account_circle_rounded,
    FeatureGroup.you,
    _all,
    'account details phone email',
  ),
  settings(
    'Settings',
    Symbols.settings_rounded,
    FeatureGroup.you,
    _all,
    'dark mode theme motion vibration reset',
  ),
  about('About', Symbols.info_rounded, FeatureGroup.you, _all, 'version licences');

  const Feature(this.title, this.icon, this.group, this.roles, [this.words = '']);

  final String title;
  final IconData icon;
  final FeatureGroup group;

  /// Who finds it on their More page. An empty set means it only opens from
  /// somewhere else in the app.
  final Set<Role> roles;

  /// Other words people might search for.
  final String words;

  /// The five tabs each role gets. The first is where the app opens.
  static List<Feature> tabsFor(Role role) => switch (role) {
    Role.student => const [today, learn, progress, chat, more],
    Role.parent => const [today, child, fees, chat, more],
    Role.teacher => const [today, classes, marking, chat, more],
    Role.admin => const [today, people, insights, chat, more],
    Role.accountant => const [today, invoices, spending, chat, more],
    Role.librarian => const [today, books, desk, chat, more],
    Role.driver => const [today, trip, riders, chat, more],
    Role.frontDesk => const [today, visitors, passes, chat, more],
  };
}
