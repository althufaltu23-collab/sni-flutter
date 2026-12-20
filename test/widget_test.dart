// A smoke test for the real app. The old file was Flutter's default counter
// template and never matched this project, so it always failed.
import 'package:flutter_test/flutter_test.dart';
import 'package:srinarayana_institute/fee_calc.dart';

void main() {
  test('fee maths behaves', () {
    final s = <String, dynamic>{
      'mfee': 1000,
      'join': DateTime.now().toIso8601String(),
      'payments': [
        {'amt': 400, 'status': 'paid'},
      ],
    };
    expect(FeeCalc.paid(s), 400);
    // Billing now starts in January, so before that month nothing is owed;
    // once it starts, what is billed minus what was paid is the due.
    final m = FeeCalc.months(s);
    final expected = (1000 * m - 400).clamp(0, double.infinity);
    expect(FeeCalc.due(s), expected);
  });
}
