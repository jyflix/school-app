import '../../app/nav.dart';
import 'approvals_page.dart';
import 'child_page.dart';
import 'consents_page.dart';
import 'gate_pass_page.dart';
import 'health_page.dart';
import 'leave_page.dart';
import 'meetings_page.dart';

export 'parent_today.dart' show ParentToday;

/// Pages for this part of the app.
final familyPages = <Feature, PageBuilder>{
  Feature.child: (arg) => ChildPage(id: arg),
  Feature.gatePass: (arg) => GatePassPage(id: arg),
  Feature.meetings: (arg) => MeetingsPage(childId: arg),
  Feature.consents: (arg) => ConsentsPage(id: arg),
  Feature.health: (arg) => HealthPage(id: arg),
  Feature.leave: (arg) =>
      arg == null ? const LeavePage() : LeaveRequestPage(arg),
  Feature.approvals: (arg) => ApprovalsPage(id: arg),
};
