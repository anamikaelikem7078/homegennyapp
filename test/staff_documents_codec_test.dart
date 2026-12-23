import 'package:flutter_test/flutter_test.dart';
import 'package:homegennyapp/features/staff/data/models/staff_dtos.dart';
import 'package:homegennyapp/features/staff/domain/models/staff_models.dart';

void main() {
  test('reads GET /staff/documents as the server sends it', () {
    // The `data` of a real response (seen in the browser console).
    final page = StaffDocumentsPageDto.fromJson({
      'documents': [
        {
          'id': '50a31090-7303-459f-9f04-85e8cafe1439',
          'type': 'Aadhaar Card',
          'status': 'Pending Verification',
          'docNumber': null,
          'uploadedAt': '2026-12-22T06:47:08.521Z',
          'uploadedBy': 'STAFF',
          'rejectionRemark': null,
          'previewUrl': '/staff/documents/50a31090-7303-459f-9f04-85e8cafe1439/preview',
        },
      ],
      'total': 1,
    });

    expect(page.items, hasLength(1));
    final d = page.items.single;
    expect(d.id, '50a31090-7303-459f-9f04-85e8cafe1439');
    expect(d.name, 'Aadhaar Card');
    expect(d.type, 'Aadhaar Card');
    expect(d.status, DocumentApprovalStatus.pending);
    expect(d.uploadedAt, contains('Dec 2026'));
    expect(d.fileUrl, '/staff/documents/50a31090-7303-459f-9f04-85e8cafe1439/preview');
  });

  test('maps the server status words', () {
    expect(StaffDtoCodec.decodeDocumentStatus('Pending Verification'), DocumentApprovalStatus.pending);
    expect(StaffDtoCodec.decodeDocumentStatus('Verified'), DocumentApprovalStatus.approved);
    expect(StaffDtoCodec.decodeDocumentStatus('APPROVED'), DocumentApprovalStatus.approved);
    expect(StaffDtoCodec.decodeDocumentStatus('Rejected'), DocumentApprovalStatus.rejected);
  });

  group('Aadhaar front and back', () {
    StaffDocument doc(String id, String at, {String type = 'Aadhaar Card', String? side, String name = 'Aadhaar Card'}) =>
        StaffDocument(
          id: id, name: name, type: type, uploadedAt: at, uploadedAtIso: at,
          status: DocumentApprovalStatus.pending, side: side,
        );

    test('the earlier upload is the front when the server gives no side', () {
      final labels = documentSideLabels([
        doc('b', '2026-12-22T07:00:05Z'),
        doc('a', '2026-12-22T07:00:01Z'),
        doc('p', '2026-12-22T07:00:00Z', type: 'PAN Card'),
      ]);
      expect(labels, {'a': 'Front', 'b': 'Back'});
    });

    test('a remembered side wins, the other side fills the gap', () {
      // The back was re-uploaded last; this device remembers it as Back.
      final labels = documentSideLabels([
        doc('f', '2026-12-22T07:00:00Z'),
        doc('b2', '2026-12-22T09:00:00Z', side: 'Back'),
      ]);
      expect(labels, {'f': 'Front', 'b2': 'Back'});
    });

    test('a side in the name is read', () {
      expect(StaffDtoCodec.decodeDocument({'id': '1', 'type': 'Aadhaar Card', 'name': 'Aadhaar Card - Back'}).side, 'Back');
      expect(StaffDtoCodec.decodeDocument({'id': '2', 'type': 'Aadhaar Card'}).side, isNull);
    });
  });

  test('still reads what the app caches', () {
    const doc = StaffDocument(
      id: 'd1', name: 'PAN front', type: 'PAN Card', uploadedAt: '12 Jan 2024',
      status: DocumentApprovalStatus.rejected, rejectionReason: 'Blurry',
    );
    final back = StaffDtoCodec.decodeDocument(StaffDtoCodec.encodeDocument(doc));
    expect(back.name, 'PAN front');
    expect(back.uploadedAt, '12 Jan 2024');
    expect(back.status, DocumentApprovalStatus.rejected);
    expect(back.rejectionReason, 'Blurry');
  });
}
