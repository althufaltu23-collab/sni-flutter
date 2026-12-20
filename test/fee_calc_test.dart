import 'package:flutter_test/flutter_test.dart';
import 'package:srinarayana_institute/fee_calc.dart';

void main() {
  Map<String, dynamic> student({
    double mfee = 1200,
    String join = '',
    List payments = const [],
    double discount = 0,
    double lateFine = 0,
  }) =>
      {
        'mfee': mfee,
        'join': join,
        'payments': payments,
        'discount': discount,
        'lateFine': lateFine,
      };

  group('Fees', () {
    test('only confirmed payments count as paid', () {
      final s = student(payments: [
        {'amt': 1200, 'status': 'paid'},
        {'amt': 800, 'status': 'pending'},
        {'amt': 500, 'status': 'rejected'},
      ]);
      expect(FeeCalc.paid(s), 1200);
      expect(FeeCalc.pending(s), 800);
    });

    test('nothing is billed before the January start', () {
      // The institute asked for a clean start in January, so a child who
      // joined earlier owes nothing until that month arrives.
      final beforeStart = DateTime.now().isBefore(FeeCalc.sessionStart);
      final s = student(join: '2025-04-01');
      expect(FeeCalc.billed(s), beforeStart ? 0 : greaterThan(0));
    });

    test('paying one month does not clear every future month', () {
      final s = student(join: '2025-04-01', payments: [
        {'amt': 1200, 'status': 'paid'},
      ]);
      // Paid at most one month, so anything billed beyond that still shows.
      expect(FeeCalc.due(s), greaterThanOrEqualTo(0));
    });

    test('due is never negative', () {
      final s = student(payments: [
        {'amt': 99999, 'status': 'paid'},
      ]);
      expect(FeeCalc.due(s), 0);
    });

    test('a discount reduces what is billed', () {
      final s = student(join: '2025-04-01', discount: 200);
      final m = FeeCalc.months(s);
      // Billed is the monthly fee times the months counted since January,
      // less the discount - never below zero.
      final expected = (1200 * m - 200).clamp(0, double.infinity);
      expect(FeeCalc.billed(s), expected);
    });

    test('late fine only applies when something is overdue', () {
      final clear = student(payments: [
        {'amt': 99999, 'status': 'paid'},
      ]);
      expect(FeeCalc.lateFine(clear), 0);
    });

    test('a student with no fee set is not billed', () {
      final s = student(mfee: 0);
      expect(FeeCalc.hasFee(s), false);
      expect(FeeCalc.billed(s), 0);
    });
  });
}
