// End-to-end test for both panels, driven entirely in code.
//
// Rules this follows, learned from the earlier failed attempts:
//   * Admin tiles live behind the "All features" tab, so that tab is opened
//     first. Student tiles are on the home screen directly.
//   * A screen counts as opened when a Back arrow / AppBar appears - never by
//     counting Scaffolds, which stays the same after a push.
//   * The list is scrolled back to the top after every tile so the next label
//     can be found again.
//   * No BACK key is pressed after login.
//
//   flutter test integration_test/app_test.dart -d emulator-5554

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

import 'package:srinarayana_institute/main.dart' as student_app;
import 'package:srinarayana_institute/main_admin.dart' as admin_app;

const adminTiles = [
  'Students', 'Attendance', 'Fees', 'Fees Due', 'Homework Inbox',
  'Sent Items', 'Receipts', 'Homework', 'Classwork', 'Exams', 'Timetable',
  'Notice Board', 'Gallery', 'Calendar', 'Quiz', 'Study Center', 'Syllabus',
  'Live Classes', 'Messages', 'CCTV', 'Health Records', 'Suggestion Box',
  'Library', 'Online Exams', 'Transport', 'Today Summary', 'Doubts',
  'Evaluated Sheets', 'PTM', 'Surveys', 'Events', 'Staff', 'Admins',
  'Classes', 'Fee Heads', 'Discounts', 'Late Fine', 'Payments', 'Reports',
  'ID Cards', 'Promote', 'Backup', 'Notifications', 'Location', 'Settings',
  'Theme', 'Language', 'Security',
];

const studentTiles = [
  'Fees', 'Homework', 'Attendance', 'Notes', 'Quiz', 'Syllabus',
  'Classwork', 'Study Center', 'Evaluated Sheets', 'Live Classes',
  'Online Exams', 'Library', 'Notice Board', 'Messages', 'Doubts',
  'Gallery', 'Notifications', 'Events', 'Calendar', 'CCTV', 'Receipts',
  'Exams', 'Reports', 'Timetable', 'ID Card', 'Admit Card', 'Profile',
  'Today Summary', 'Health Records', 'Transport', 'Surveys', 'PTM',
  'Suggestion Box', 'Theme', 'Settings', 'Change Password', 'Language',
  'Backup', 'Location',
];

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  final errors = <String>[];
  FlutterError.onError = (d) => errors.add(d.exceptionAsString());

  Future<void> login(WidgetTester tester, String id, String pin) async {
    await tester.pump(const Duration(seconds: 5));
    final f = find.byType(TextField);
    if (f.evaluate().length < 2) return;
    await tester.enterText(f.first, id);
    await tester.pumpAndSettle();
    await tester.enterText(f.at(1), pin);
    await tester.pumpAndSettle();
    final b = find.text('Login');
    if (b.evaluate().isNotEmpty) await tester.tap(b.first);
    await tester.pump(const Duration(seconds: 20));
    await tester.pumpAndSettle(const Duration(seconds: 6));
  }

  /// Scrolls the page down until the label is on screen.
  Future<bool> bringIntoView(WidgetTester tester, String label) async {
    if (find.text(label).evaluate().isNotEmpty) return true;
    for (var i = 0; i < 30; i++) {
      final scrollable = find.byType(Scrollable);
      if (scrollable.evaluate().isEmpty) return false;
      try {
        await tester.drag(scrollable.first, const Offset(0, -300),
            warnIfMissed: false);
        await tester.pump(const Duration(milliseconds: 300));
      } catch (_) {
        return false;
      }
      if (find.text(label).evaluate().isNotEmpty) return true;
    }
    return find.text(label).evaluate().isNotEmpty;
  }

  Future<void> backToTop(WidgetTester tester) async {
    for (var i = 0; i < 30; i++) {
      final scrollable = find.byType(Scrollable);
      if (scrollable.evaluate().isEmpty) return;
      try {
        await tester.drag(scrollable.first, const Offset(0, 300),
            warnIfMissed: false);
        await tester.pump(const Duration(milliseconds: 200));
      } catch (_) {
        return;
      }
    }
  }

  Future<String> visit(WidgetTester tester, String label) async {
    if (!await bringIntoView(tester, label)) return 'MISSING  $label';

    final before = errors.length;
    try {
      await tester.tap(find.text(label).first, warnIfMissed: false);
    } catch (e) {
      return 'TAPFAIL  $label';
    }
    await tester.pump(const Duration(seconds: 3));
    await tester.pumpAndSettle(const Duration(seconds: 2));

    // Only a pushed screen has a back arrow.
    final opened = find.byTooltip('Back').evaluate().isNotEmpty ||
        find.byType(AppBar).evaluate().isNotEmpty;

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
    await backToTop(tester);

    final newErrors = errors.skip(before).toList();
    if (newErrors.isNotEmpty) {
      return 'ERROR    $label - ${newErrors.first.split('\n').first}';
    }
    if (!opened) return 'NOOPEN   $label';
    return 'PASS     $label';
  }

  testWidgets('admin: every tile behind All features', (tester) async {
    admin_app.main();
    await tester.pumpAndSettle(const Duration(seconds: 3));
    await login(tester, 'ADM-1', '2027');

    // The 49 tiles live behind this tab, not on the home page.
    final all = find.text('All features');
    // ignore: avoid_print
    print('ALL FEATURES button found: ${all.evaluate().length}');
    if (all.evaluate().isNotEmpty) {
      await tester.tap(all.first, warnIfMissed: false);
      await tester.pump(const Duration(seconds: 3));
      await tester.pumpAndSettle(const Duration(seconds: 2));
    }
    // ignore: avoid_print
    print('GRID ready: ${find.text('Students').evaluate().isNotEmpty}');

    final report = <String>[];
    for (final t in adminTiles) {
      report.add(await visit(tester, t));
    }

    // ignore: avoid_print
    print('===== ADMIN =====');
    for (final r in report) {
      // ignore: avoid_print
      print(r);
    }
    final bad = report.where((r) => !r.startsWith('PASS')).toList();
    // ignore: avoid_print
    print('ADMIN OK ${report.length - bad.length}/${report.length}');
    expect(bad, isEmpty, reason: bad.join('\n'));
  }, timeout: const Timeout(Duration(minutes: 40)));

  testWidgets('student: every tile on home', (tester) async {
    student_app.main();
    await tester.pumpAndSettle(const Duration(seconds: 3));
    await login(tester, 'SNI-001', '1234');

    final report = <String>[];
    for (final t in studentTiles) {
      report.add(await visit(tester, t));
    }

    // ignore: avoid_print
    print('===== STUDENT =====');
    for (final r in report) {
      // ignore: avoid_print
      print(r);
    }
    final bad = report.where((r) => !r.startsWith('PASS')).toList();
    // ignore: avoid_print
    print('STUDENT OK ${report.length - bad.length}/${report.length}');
    expect(bad, isEmpty, reason: bad.join('\n'));
  }, timeout: const Timeout(Duration(minutes: 40)));
}
