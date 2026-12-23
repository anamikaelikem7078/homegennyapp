import 'package:flutter_test/flutter_test.dart';
import 'package:homegennyapp/common/data/repositories/auth_repository_impl.dart';

void main() {
  group('demo auth', () {
    // Login is by phone number; the demo numbers share one password.
    test('recognizes the built-in demo credentials', () {
      for (final phone in ['9800000004', '9800000002', '9800000001', ' 9800000004 ']) {
        expect(AuthRepositoryImpl.isDemoCredentials(phone, 'HomeGenny@2024'), isTrue, reason: phone);
      }

      expect(AuthRepositoryImpl.isDemoCredentials('9800000004', 'wrong-password'), isFalse);
      expect(AuthRepositoryImpl.isDemoCredentials('9812345678', 'HomeGenny@2024'), isFalse);
    });
  });
}
