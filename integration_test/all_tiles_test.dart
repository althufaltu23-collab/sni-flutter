// Opens every tile in both apps on a real emulator, by label rather than by
// screen coordinate, and prints a named PASS/FAIL line for each one.
//
//   flutter test integration_test/all_tiles_test.dart -d emulator-5554

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

import 'package:srinarayana_institute/main.dart' as student_app;
import 'package:srinarayana_institute/main_admin.dart' as admin_app;

const studentTiles = [
  'Fees', 'Homework', 'Attendance', 'Notes', 'Quiz', 'Syllabus',
  'Classwork', 'Study Center', 'Evaluated Sheets', 'Live Classes',
  'Online Exams', 'Library', 'Notice Board', 'Messages', 'Doubts',
  'Gallery', 'Notifications', 'Events', 'Receipts', 'Exams', 'Reports',
  'Timetable', 'ID Card', 'Admit Card', 'Profile', 'Today Summary',
  'Health Records', 'Transport', 'Surveys', 'PTM', 'Suggestion Box',
  'Theme', 'Settings', 'Change Password', 'Language', 'Backup', 'Location',
];

const adminTiles = [
  'New Admission', 'Students', 'Admins', 'Staff', 'Classes', 'Attendance',
  'Fees', 'Receipts', 'Reports', 'Homework', 'Classwork', 'Notices',
  'Gallery', 'Timetable', 'Syllabus', 'Study Material', 'Quizzes',
  'Online Exams', 'Marks', 'Evaluated Sheets', 'Doubts', 'Messages',
  'PTM', 'Surveys', 'Events', 'Transport', 'Library', 'Health Records',
  'CCTV', 'Location', 'Today Summary', 'Suggestion Box', 'Sent Items',
  'Inbox', 'Notifications', 'Discounts', 'Fee Heads', 'Late Fine',
  'Payments', 'Fees Due', 'Homework Inbox', 'Theme', 'Language',
  'Security', 'Backup',
];

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  Future<void> login(WidgetTester tester, String id, String pin) async {
    await tester.pump(const Duration(seconds: 5));
    final fields = find.byType(TextField);
    if (fields.evaluate().length < 2) return;
    await tester.enterText(fields.first, id);
    await tester.pumpAndSettle();
    await tester.enterText(fields.at(1), pin);
    await tester.pumpAndSettle();
    final btn = find.text('Login');
    if (btn.evaluate().isNotEmpty) await tester.tap(btn.first);
    await tester.pump(const Duration(seconds: 15));
    await tester.pumpAndSettle(const Duration(seconds: 4));
  }

  /// Opens one tile and comes back, then scrolls the list to the top again.
  Future<String> visit(WidgetTester tester, String label) async {
    if (find.text(label).evaluate().isEmpty) {
      try {
        await tester.scrollUntilVisible(
          find.text(label), 250,
          scrollable: find.byType(Scrollable).first,
          maxScrolls: 60,
        );
        await tester.pumpAndSettle(const Duration(seconds: 1));
      } catch (_) {}
    }

    if (find.text(label).evaluate().isEmpty) return 'MISSING  $label';

    try {
      await tester.tap(find.text(label).first, warnIfMissed: false);
      await tester.pump(const Duration(seconds: 4));
      await tester.pumpAndSettle(const Duration(seconds: 2));

      final opened = find.byType(Scaffold).evaluate().length > 1 ||
          find.text(label).evaluate().isEmpty;
      final result = opened ? 'OPENED   $label' : 'BLANK    $label';

      final back = find.byTooltip('Back');
      if (back.evaluate().isNotEmpty) {
        await tester.tap(back.first, warnIfMissed: false);
      } else {
        try {
          tester.state<NavigatorState>(find.byType(Navigator).first).pop();
        } catch (_) {}
      }
      await tester.pump(const Duration(seconds: 2));
      await tester.pumpAndSettle(const Duration(seconds: 1));

      // back to the top so the next label can be found
      try {
        await tester.drag(find.byType(Scrollable).first,
            const Offset(0, 4000), warnIfMissed: false);
        await tester.pumpAndSettle(const Duration(seconds: 1));
      } catch (_) {}

      return result;
    } catch (e) {
      return 'FAILED   $label — ${e.toString().split('\n').first}';
    }
  }

  testWidgets('student: every tile', (tester) async {
    student_app.main();
    await tester.pumpAndSettle(const Duration(seconds: 3));
    await login(tester, 'SNI-001', '1234');

    final report = <String>[];
    for (final t in studentTiles) {
      report.add(await visit(tester, t));
    }

    // ignore: avoid_print
    print('===== STUDENT TILES =====');
    for (final r in report) {
      // ignore: avoid_print
      print(r);
    }
    // ignore: avoid_print
    print('===== STUDENT DONE =====');
  }, timeout: const Timeout(Duration(minutes: 30)));

  testWidgets('admin: every tile', (tester) async {
    admin_app.main();
    await tester.pumpAndSettle(const Duration(seconds: 3));
    await login(tester, 'ADM-1', '2027');

    final report = <String>[];
    for (final t in adminTiles) {
      report.add(await visit(tester, t));
    }

    // ignore: avoid_print
    print('===== ADMIN TILES =====');
    for (final r in report) {
      // ignore: avoid_print
      print(r);
    }
    // ignore: avoid_print
    print('===== ADMIN DONE =====');
  }, timeout: const Timeout(Duration(minutes: 30)));
}
