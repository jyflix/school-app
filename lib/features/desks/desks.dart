import '../../app/nav.dart';
import 'book_page.dart';
import 'books.dart';
import 'late_log.dart';
import 'lending_desk.dart';
import 'library_page.dart';
import 'overdue.dart';
import 'passes.dart';
import 'reservations.dart';
import 'visitors.dart';

export 'front_desk_today.dart' show FrontDeskToday;
export 'librarian_today.dart' show LibrarianToday;

/// Pages for the library and the front desk.
final desksPages = <Feature, PageBuilder>{
  Feature.books: (id) => id == null ? const BooksPage() : BookPage(id),
  Feature.desk: (_) => const LendingDesk(),
  Feature.library: (id) => id == null ? const LibraryPage() : BookPage(id),
  Feature.reservations: (_) => const ReservationsPage(),
  Feature.overdue: (_) => const OverduePage(),
  Feature.visitors: (_) => const VisitorsPage(),
  Feature.passes: (id) => id == null ? const PassesPage() : PassPage(id),
  Feature.lateLog: (_) => const LateLogPage(),
};
