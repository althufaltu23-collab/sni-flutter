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

    test('paying one month does not clear every future month', () {
      final now = DateTime.now();
      final join = DateTime(now.year, now.month - 2, 1).toIso8601String();
      final s = student(join: join, payments: [
        {'amt': 1200, 'status': 'paid'},
      ]);
      // three months billed, one paid
      expect(FeeCalc.due(s), greaterThan(0));
    });

    test('due is never negative', () {
      final s = student(payments: [
        {'amt': 99999, 'status': 'paid'},
      ]);
      expect(FeeCalc.due(s), 0);
    });

    test('a discount reduces what is billed', () {
      final now = DateTime.now();
      final join = DateTime(now.year, now.month, 1).toIso8601String();
      final s = student(join: join, discount: 200);
      expect(FeeCalc.billed(s), 1000);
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
