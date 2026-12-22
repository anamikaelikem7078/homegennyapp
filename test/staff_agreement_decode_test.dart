import 'package:flutter_test/flutter_test.dart';
import 'package:homegennyapp/features/staff/data/models/staff_dtos.dart';
import 'package:homegennyapp/features/staff/domain/models/staff_models.dart';

// QA R9 / WP1.7: GET /staff/agreement as the server sends it.
void main() {
  test('signed A1 shows Signed', () {
    final a = StaffDtoCodec.decodeAgreement({
      'agreements': [
        {'id': 'x', 'type': 'A1', 'status': 'SIGNED', 'signed': true, 'updatedAt': '2026-12-01T10:00:00.000Z'},
      ],
      'hasSigned': true,
      'signAt': '/agreements/{id}/sign',
    });
    expect(a.status, AgreementStatus.signed);
    expect(a.items.single.title, 'Agreement with HomeGenny');
    expect(a.signedAt, '2026-12-01T10:00:00.000Z');
  });

  test('pending agreement waits for signature', () {
    final a = StaffDtoCodec.decodeAgreement({
      'agreements': [
        {'id': 'y', 'type': 'A1', 'status': 'PENDING', 'signed': false},
      ],
      'hasSigned': false,
    });
    expect(a.status, AgreementStatus.pending);
    expect(a.signedAt, isNull);
  });

  test('no agreement yet is not issued', () {
    final a = StaffDtoCodec.decodeAgreement({'agreements': [], 'hasSigned': false});
    expect(a.status, AgreementStatus.notIssued);
  });

  test('only void agreements are expired', () {
    final a = StaffDtoCodec.decodeAgreement({
      'agreements': [
        {'id': 'z', 'type': 'A2', 'status': 'VOID', 'signed': false},
      ],
      'hasSigned': false,
    });
    expect(a.status, AgreementStatus.expired);
  });
}
