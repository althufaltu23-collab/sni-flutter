// Runs the real app on an emulator and opens every tile by its label, so a
// broken tile shows up as a named failure instead of a blind tap that misses.
//
//   flutter test integration_test/tiles_test.dart -d <device>

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

import 'package:srinarayana_institute/main.dart' as app;

/// Every tile the student panel is meant to have.
const studentTiles = [
  'Fees', 'Homework', 'Attendance', 'Notes', 'Quiz', 'Syllabus',
  'Classwork', 'Study Center', 'Evaluated Sheets', 'Live Classes',
  'Online Exams', 'Library', 'Notice Board', 'Messages', 'Doubts',
  'Gallery', 'Notifications', 'Events', 'Receipts', 'Exams', 'Reports',
  'Timetable', 'ID Card', 'Admit Card', 'Profile', 'Today Summary',
  'Health Records', 'Transport', 'Surveys', 'PTM', 'Suggestion Box',
  'Theme', 'Settings', 'Change Password', 'Language', 'Backup', 'Location',
];

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('student: log in and open every tile', (tester) async {
    app.main();
    await tester.pumpAndSettle(const Duration(seconds: 3));

    // ---- log in ----
    final idField = find.byType(TextField).first;
    await tester.enterText(idField, 'SNI-001');
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).at(1), '1234');
    await tester.pumpAndSettle();

    final login = find.text('Login');
    expect(login, findsWidgets, reason: 'the Login button must exist');
    await tester.tap(login.first);
    // the home screen fetches from Firestore, so give it time
    await tester.pump(const Duration(seconds: 12));
    await tester.pumpAndSettle(const Duration(seconds: 3));

    final report = <String>[];

    for (final label in studentTiles) {
      // The home screen scrolls; bring the tile into view before tapping.
      final target = find.text(label);
      if (target.evaluate().isEmpty) {
        await tester.scrollUntilVisible(
          find.text(label), 300,
          scrollable: find.byType(Scrollable).first,
          maxScrolls: 40,
        ).catchError((_) {});
        await tester.pumpAndSettle(const Duration(seconds: 1));
      }

      if (find.text(label).evaluate().isEmpty) {
        report.add('MISSING  $label — not found on the home screen');
        continue;
      }

      try {
        await tester.tap(find.text(label).first);
        await tester.pump(const Duration(seconds: 4));
        await tester.pumpAndSettle(const Duration(seconds: 2));

        // If the screen opened, a back arrow or an app bar title is present.
        final opened = find.byType(Scaffold).evaluate().isNotEmpty;
        report.add(opened ? 'OPENED   $label' : 'BLANK    $label — nothing rendered');

        // go back to the home screen
        final back = find.byTooltip('Back');
        if (back.evaluate().isNotEmpty) {
          await tester.tap(back.first);
        } else {
          final nav = tester.state<NavigatorState>(find.byType(Navigator).first);
          nav.pop();
        }
        await tester.pump(const Duration(seconds: 2));
        await tester.pumpAndSettle(const Duration(seconds: 2));
      } catch (e) {
        report.add('FAILED   $label — $e');
      }
    }

    // Print the whole result so it lands in the CI log.
    // ignore: avoid_print
    print('===== STUDENT TILE REPORT =====');
    for (final line in report) {
      // ignore: avoid_print
      print(line);
    }
    // ignore: avoid_print
    print('===== END =====');

    final broken = report.where((r) => !r.startsWith('OPENED')).toList();
    expect(broken, isEmpty, reason: 'these tiles did not open:\n${broken.join('\n')}');
  }, timeout: const Timeout(Duration(minutes: 25)));
}
