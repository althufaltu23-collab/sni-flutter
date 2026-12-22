// End-to-end test for both panels, driven entirely in code.
//
// Opens every tile, watches for FlutterError / exceptions, and prints one
// PASS/FAIL line per tile. Run on an emulator:
//
//   flutter test integration_test/app_test.dart -d emulator-5554
//
// No screenshots and no coordinate taps: everything goes through the widget
// tree, which is far faster and cannot miss.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

import 'package:srinarayana_institute/main.dart' as student_app;
import 'package:srinarayana_institute/main_admin.dart' as admin_app;

/// Every tile the admin panel lists in _features.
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

/// Every tile the student home screen shows.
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

  /// Collects every framework error raised while a tile is open.
  final errors = <String>[];
  FlutterError.onError = (details) {
    errors.add(details.exceptionAsString());
  };

  Future<void> login(WidgetTester tester, String id, String pin) async {
    await tester.pump(const Duration(seconds: 5));
    final fields = find.byType(TextField);
    if (fields.evaluate().length < 2) return;
    await tester.enterText(fields.first, id);
    await tester.pumpAndSettle();
    await tester.enterText(fields.at(1), pin);
    await tester.pumpAndSettle();
    final btn = find.text('Login');
    // ignore: avoid_print
    print('LOGIN fields=${fields.evaluate().length} button=${btn.evaluate().length}');
    if (btn.evaluate().isNotEmpty) await tester.tap(btn.first);
    // the home screen fetches from Firestore
    await tester.pump(const Duration(seconds: 20));
    await tester.pumpAndSettle(const Duration(seconds: 6));

    // Report what we ended up on, so a failed login is obvious.
    final stillLogin = find.text('Login').evaluate().isNotEmpty;
    final onHome = find.text('All features').evaluate().isNotEmpty ||
        find.text('Admin Panel').evaluate().isNotEmpty;
    // ignore: avoid_print
    print('LOGIN result: stillOnLogin=$stillLogin onHome=$onHome');
  }

  /// Scrolls the list until the label is on screen. Returns false if absent.
  Future<bool> bringIntoView(WidgetTester tester, String label) async {
    if (find.text(label).evaluate().isNotEmpty) return true;
    for (var i = 0; i < 25; i++) {
      try {
        await tester.drag(find.byType(Scrollable).first,
            const Offset(0, -320), warnIfMissed: false);
        await tester.pump(const Duration(milliseconds: 350));
      } catch (_) {
        break;
      }
      if (find.text(label).evaluate().isNotEmpty) return true;
    }
    return find.text(label).evaluate().isNotEmpty;
  }

  Future<void> backToTop(WidgetTester tester) async {
    for (var i = 0; i < 25; i++) {
      try {
        await tester.drag(find.byType(Scrollable).first,
            const Offset(0, 320), warnIfMissed: false);
        await tester.pump(const Duration(milliseconds: 250));
      } catch (_) {
        break;
      }
    }
  }

  /// Opens one tile, checks it rendered without an error, and returns.
  Future<String> visit(WidgetTester tester, String label) async {
    final found = await bringIntoView(tester, label);
    if (!found) return 'MISSING  $label';

    final before = errors.length;

    try {
      await tester.tap(find.text(label).first, warnIfMissed: false);
    } catch (e) {
      return 'TAPFAIL  $label — ${e.toString().split('\n').first}';
    }
    await tester.pump(const Duration(seconds: 3));
    await tester.pumpAndSettle(const Duration(seconds: 2));

    // A pushed screen always shows a back arrow; the home grid does not.
    final opened = find.byTooltip('Back').evaluate().isNotEmpty ||
        find.byType(AppBar).evaluate().isNotEmpty;
    final newErrors = errors.skip(before).toList();

    // leave the screen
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

    if (newErrors.isNotEmpty) {
      return 'ERROR    $label — ${newErrors.first.split('\n').first}';
    }
    if (!opened) {
      return 'NOOPEN   $label — no back arrow appeared';
    }
    return 'PASS     $label';
  }

  testWidgets('admin: every tile opens cleanly', (tester) async {
    admin_app.main();
    await tester.pumpAndSettle(const Duration(seconds: 3));
    await login(tester, 'ADM-1', '2027');

    // The full tile grid sits behind the "All features" tab.
    final all = find.text('All features');
    if (all.evaluate().isNotEmpty) {
      await tester.tap(all.first, warnIfMissed: false);
      await tester.pump(const Duration(seconds: 3));
      await tester.pumpAndSettle(const Duration(seconds: 2));
    }
    // ignore: avoid_print
    print('ADMIN grid open: ${find.text('Students').evaluate().isNotEmpty}');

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

  testWidgets('student: every tile opens cleanly', (tester) async {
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
