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
    expect(FeeCalc.due(s), 600);
  });
}
