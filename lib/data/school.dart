import 'package:provider/provider.dart';
import 'package:provider/single_child_widget.dart';

import 'clock.dart';
import 'models/models.dart';
import 'seed/seed_community.dart';
import 'seed/seed_learning.dart';
import 'seed/seed_operations.dart';
import 'seed/seed_people.dart';
import 'stores/stores.dart';

/// Every store in the app, wired together.
///
/// [School.demo] fills them with a small working school whose dates are always
/// relative to today.
class School {
  School._({
    required this.clock,
    required this.session,
    required this.directory,
    required this.inbox,
    required this.timetable,
    required this.attendance,
    required this.homework,
    required this.exams,
    required this.learning,
    required this.community,
    required this.chat,
    required this.leave,
    required this.frontDesk,
    required this.family,
    required this.admissions,
    required this.finance,
    required this.library,
    required this.transport,
    required this.canteen,
    required this.recognition,
  });

  factory School.demo(SchoolClock clock) {
    final now = clock.now;
    final today = clock.today;
    final people = demoPeople(today);
    final students = people.whereType<Student>().toList();
    final staff = people.whereType<Staff>().toList();
    final lessons = demoLessons();

    final inbox = InboxStore(clock, alerts: demoAlerts(now));
    final directory = DirectoryStore(
      clock,
      inbox: inbox,
      info: demoSchoolInfo,
      people: people,
      classes: demoClasses,
    );
    final away = demoLeave(now, students, lessons);
    final timetable = TimetableStore(
      clock,
      directory: directory,
      inbox: inbox,
      lessons: lessons,
      covers: away.covers,
    );
    final desk = demoFrontDesk(now, students);
    final termStart = addDays(today, -(7 * 14 + today.weekday - 1));
    final attendance = AttendanceStore(
      clock,
      directory: directory,
      inbox: inbox,
      termStart: termStart,
      recordedFrom: today,
      registers: demoRegisters(
        now,
        students,
        lates: desk.lates,
        seen: {
          for (final v in desk.visits)
            if (sameDay(v.at, now)) v.studentId,
          for (final p in desk.passes)
            if (sameDay(p.pickupAt, now)) p.studentId,
        },
      ),
      lates: desk.lates,
    );
    final work = demoHomework(now, students);
    final homework = HomeworkStore(
      clock,
      directory: directory,
      inbox: inbox,
      timetable: timetable,
      homework: work.homework,
      submissions: work.submissions,
    );
    final tests = demoExams(now, students);
    final exams = ExamStore(
      clock,
      directory: directory,
      inbox: inbox,
      attendance: attendance,
      exams: tests.exams,
      papers: tests.papers,
      marks: tests.marks,
    );
    final quizzes = demoQuizzes(now);
    final learning = LearningStore(
      clock,
      directory: directory,
      inbox: inbox,
      timetable: timetable,
      quizzes: quizzes,
      attempts: demoAttempts(now, quizzes, students),
      decks: demoDecks,
      notes: demoNotes,
      units: demoUnits(),
      doubts: demoDoubts(now, students),
      tasks: demoTasks(now),
      focus: demoFocus(now),
      moods: demoMoods(now),
    );
    final community = CommunityStore(
      clock,
      directory: directory,
      inbox: inbox,
      notices: demoNotices(now, people),
      events: demoEvents(now, people),
      polls: demoPolls(now, people),
      clubs: demoClubs(students),
      lost: demoLost(now),
    );
    final money = demoFinance(now, students, staff);
    final lending = demoLoans(now, students);
    final library = LibraryStore(
      clock,
      directory: directory,
      inbox: inbox,
      books: demoBooks,
      loans: lending.loans,
      reservations: lending.reservations,
    );
    final frontDesk = FrontDeskStore(
      clock,
      directory: directory,
      inbox: inbox,
      attendance: attendance,
      visitors: desk.visitors,
      passes: desk.passes,
      visits: desk.visits,
      tickets: desk.tickets,
    );
    final buses = demoTransport(now, students);
    final lunch = demoCanteen(now, students);
    final canteen = CanteenStore(
      clock,
      directory: directory,
      inbox: inbox,
      dishes: demoDishes,
      weeklyMenu: demoMenu,
      orders: lunch.orders,
      wallet: lunch.wallet,
    );
    final meetings = demoFamily(now, students, staff);

    return School._(
      clock: clock,
      session: SessionStore(clock, directory: directory),
      directory: directory,
      inbox: inbox,
      timetable: timetable,
      attendance: attendance,
      homework: homework,
      exams: exams,
      learning: learning,
      community: community,
      chat: ChatStore(
        clock,
        directory: directory,
        inbox: inbox,
        threads: demoChats(now, students),
      ),
      leave: LeaveStore(
        clock,
        directory: directory,
        inbox: inbox,
        attendance: attendance,
        timetable: timetable,
        canteen: canteen,
        requests: away.requests,
      ),
      frontDesk: frontDesk,
      family: FamilyStore(
        clock,
        directory: directory,
        inbox: inbox,
        timetable: timetable,
        slots: meetings.slots,
        forms: meetings.forms,
      ),
      admissions: AdmissionsStore(
        clock,
        directory: directory,
        inbox: inbox,
        applicants: demoApplicants(now),
      ),
      finance: FinanceStore(
        clock,
        directory: directory,
        inbox: inbox,
        invoices: money.invoices,
        payments: money.payments,
        expenses: money.expenses,
        payslips: money.payslips,
      ),
      library: library,
      transport: TransportStore(
        clock,
        directory: directory,
        inbox: inbox,
        attendance: attendance,
        frontDesk: frontDesk,
        routes: demoRoutes,
        trips: buses.trips,
        checks: buses.checks,
      ),
      canteen: canteen,
      recognition: RecognitionStore(
        clock,
        directory: directory,
        inbox: inbox,
        attendance: attendance,
        homework: homework,
        exams: exams,
        learning: learning,
        library: library,
        community: community,
        merits: demoMerits(now, students, staff),
        housePoints: demoHousePoints,
      ),
    );
  }

  final SchoolClock clock;
  final SessionStore session;
  final DirectoryStore directory;
  final InboxStore inbox;
  final TimetableStore timetable;
  final AttendanceStore attendance;
  final HomeworkStore homework;
  final ExamStore exams;
  final LearningStore learning;
  final CommunityStore community;
  final ChatStore chat;
  final LeaveStore leave;
  final FrontDeskStore frontDesk;
  final FamilyStore family;
  final AdmissionsStore admissions;
  final FinanceStore finance;
  final LibraryStore library;
  final TransportStore transport;
  final CanteenStore canteen;
  final RecognitionStore recognition;

  /// Everything that gets saved. The directory comes first because the others
  /// look people up in it; the session comes last.
  List<SchoolStore> get stores => [
    directory,
    inbox,
    timetable,
    attendance,
    homework,
    exams,
    learning,
    community,
    chat,
    leave,
    frontDesk,
    family,
    admissions,
    finance,
    library,
    transport,
    canteen,
    recognition,
    session,
  ];

  /// Makes every store available to widgets through `context.watch` and
  /// `context.read`.
  List<SingleChildWidget> get providers => [
    ChangeNotifierProvider.value(value: clock),
    ChangeNotifierProvider.value(value: session),
    ChangeNotifierProvider.value(value: directory),
    ChangeNotifierProvider.value(value: inbox),
    ChangeNotifierProvider.value(value: timetable),
    ChangeNotifierProvider.value(value: attendance),
    ChangeNotifierProvider.value(value: homework),
    ChangeNotifierProvider.value(value: exams),
    ChangeNotifierProvider.value(value: learning),
    ChangeNotifierProvider.value(value: community),
    ChangeNotifierProvider.value(value: chat),
    ChangeNotifierProvider.value(value: leave),
    ChangeNotifierProvider.value(value: frontDesk),
    ChangeNotifierProvider.value(value: family),
    ChangeNotifierProvider.value(value: admissions),
    ChangeNotifierProvider.value(value: finance),
    ChangeNotifierProvider.value(value: library),
    ChangeNotifierProvider.value(value: transport),
    ChangeNotifierProvider.value(value: canteen),
    ChangeNotifierProvider.value(value: recognition),
  ];
}
