import 'package:flutter_test/flutter_test.dart';
import 'package:srinarayana_institute/api.dart';

void main() {
  group('PIN hash', () {
    test('1234 matches the value stored in Firebase', () {
      expect(Api.hashPin('1234'), 'p1\$fdc422fc9d984d1d');
    });
    test('letters are allowed and produce a stable hash', () {
      expect(Api.hashPin('abcd'), Api.hashPin('abcd'));
    });
    test('different PINs give different hashes', () {
      expect(Api.hashPin('1234'), isNot(Api.hashPin('4321')));
    });
    test('empty PIN still hashes', () {
      expect(Api.hashPin(''), startsWith('p1\$'));
    });
  });

  group('login', () {
    final db = {
      'students': [
        {'id': 'SNI-001', 'name': 'A', 'pin': '1234'},
        {'id': 'SNI-009', 'name': 'B', 'pin': 'p1\$fdc422fc9d984d1d'},
      ]
    };
    test('plain PIN works', () {
      expect(Api.findStudent(db, 'SNI-001', '1234'), isNotNull);
    });
    test('hashed PIN works', () {
      expect(Api.findStudent(db, 'SNI-009', '1234'), isNotNull);
    });
    test('wrong PIN rejected', () {
      expect(Api.findStudent(db, 'SNI-001', '9999'), isNull);
    });
    test('wrong ID rejected', () {
      expect(Api.findStudent(db, 'SNI-XXX', '1234'), isNull);
    });
  });
}
