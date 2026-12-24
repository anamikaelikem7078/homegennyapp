import 'package:flutter_test/flutter_test.dart';
import 'package:homegennyapp/features/staff/data/models/staff_dtos.dart';
import 'package:homegennyapp/features/staff/domain/models/staff_models.dart';

/// QA WP3.11: GET /staff/documents sends `{documents: [...]}` with the
/// server's own statuses; the app read `items` and crashed on the fields.
void main() {
  test('reads the server documents list and its statuses', () {
    final page = StaffDocumentsPageDto.fromJson({
      'documents': [
        {'id': 'a', 'type': 'Aadhaar Card', 'status': 'Rejected', 'uploadedAt': '2026-12-23T00:00:00Z', 'rejectionRemark': 'Photo is blurred'},
        {'id': 'b', 'type': 'PAN Card', 'status': 'Pending Verification', 'uploadedAt': '2026-12-23T00:00:00Z'},
        {'id': 'c', 'type': 'Police Verification Certificate', 'status': 'Valid', 'uploadedAt': '2026-12-01T00:00:00Z'},
      ],
      'total': 3,
    });
    expect(page.items.length, 3);
    expect(page.items[0].status, DocumentApprovalStatus.rejected);
    expect(page.items[0].rejectionReason, 'Photo is blurred');
    expect(page.items[0].name, 'Aadhaar Card');
    expect(page.items[1].status, DocumentApprovalStatus.pending);
    expect(page.items[2].status, DocumentApprovalStatus.approved);
  });

  test('the older dummy shape still reads', () {
    final d = StaffDtoCodec.decodeDocument({
      'id': 'x', 'name': 'Aadhaar', 'type': 'aadhaar', 'uploaded_at': '2026-01-01', 'status': 'pending',
    });
    expect(d.status, DocumentApprovalStatus.pending);
    expect(d.uploadedAt, '1 Jan 2026'); // shown as a readable date
  });
}
