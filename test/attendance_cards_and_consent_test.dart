import 'package:flutter_test/flutter_test.dart';
import 'package:homegennyapp/core/legal/legal_models.dart';
import 'package:homegennyapp/core/onboarding/onboarding_models.dart';
import 'package:homegennyapp/features/client/domain/models/attendance_card_models.dart';
import 'package:homegennyapp/features/client/presentation/navigation/client_routes.dart';

void main() {
  group('consent', () {
    test('consent_required parses from /me/onboarding', () {
      final s = OnboardingStatus.fromJson({
        'profile_complete': true,
        'consent_required': [
          {'type': 'CLIENT_TERMS', 'version': 1},
          {'type': 'PRIVACY', 'version': 2},
        ],
      });
      expect(s.consentRequired.map((c) => '${c.type}:${c.version}'), ['CLIENT_TERMS:1', 'PRIVACY:2']);
      expect(OnboardingStatus.fromJson({'profile_complete': true}).consentRequired, isEmpty);
    });

    test('accept body echoes the list', () {
      final items = ConsentItem.listFrom([
        {'type': 'STAFF_TERMS', 'version': 3},
        'junk',
      ]);
      expect([for (final i in items) i.toJson()], [
        {'type': 'STAFF_TERMS', 'version': 3},
      ]);
    });

    test('legal document and slugs', () {
      final d = LegalDocument.fromJson({
        'type': 'CLIENT_TERMS',
        'version': 1,
        'title': 'Terms & Conditions for Clients',
        'updated_at': '2026-12-22',
        'body_md': '# Hi',
      });
      expect(d.title, 'Terms & Conditions for Clients');
      expect(LegalDocType.slug(LegalDocType.staffTerms), 'staff-terms');
      expect(LegalDocType.fromSlug('client-terms'), LegalDocType.clientTerms);
    });
  });

  group('attendance cards', () {
    final page = AttendanceCardsPage.fromJson({
      'period': {'type': 'WEEK', 'from': '2026-12-14', 'to': '2026-12-20', 'label': 'Week · 14–20 Dec', 'ended': true},
      'previous': '2026-12-07',
      'next': '2026-12-21',
      'pending_count': 2,
      'cards': [
        {
          'placement_id': 'p1',
          'staff': {
            'id': 's1',
            'first_name': 'Anamika',
            'series': 'SC',
            'series_label': 'Skilled Caretaker',
            'photo_url': '/client/staff/s1/photo',
          },
          'days': [
            {
              'date': '2026-12-14',
              'day_of_month': 14,
              'day_name': 'Monday',
              'day_abbr': 'Mon',
              'day_short': 'M',
              'attendance': 'PRESENT',
              'client_status': 'PENDING',
              'color': 'GREEN',
              'attendance_id': 'a1',
              'future': false,
            },
          ],
          'summary': {'present': 6, 'half_day': 0, 'absent': 0, 'leave': 0, 'none': 1, 'marked': 6, 'total_days': 7},
          'approval': {
            'status': 'PENDING',
            'can_approve': true,
            'blocked_reason': null,
            'changed_after_approval': false,
            'approved_at': null,
            'approved_via': null,
          },
        },
      ],
    });

    test('parses the brief sample', () {
      expect(page.period.type, CardPeriodType.week);
      expect(page.period.anchor, '2026-12-14');
      expect(page.next, '2026-12-21');
      final card = page.cards.single;
      expect(card.staff.seriesLabel, 'Skilled Caretaker');
      expect(card.days.single.dayShort, 'M');
      expect(card.days.single.color, CardDayColor.green);
      expect(card.summary.present, 6);
      expect(card.canApprove, isTrue);
    });

    test('month anchor is YYYY-MM', () {
      final p = CardPeriod.fromJson({'type': 'MONTH', 'from': '2026-11-01', 'to': '2026-11-30', 'label': 'Nov', 'ended': true});
      expect(p.anchor, '2026-11');
    });

    test('pending summary picks the first period to approve', () {
      final s = PendingCardsSummary.fromJson({
        'total': 3,
        'periods': [
          {'type': 'WEEK', 'from': '2026-12-07', 'to': '2026-12-13', 'label': 'a', 'ended': true, 'pending': 0, 'blocked': 1},
          {'type': 'WEEK', 'from': '2026-12-14', 'to': '2026-12-20', 'label': 'b', 'ended': true, 'pending': 1, 'blocked': 0},
        ],
      });
      expect(s.firstPending?.period.from, '2026-12-14');
    });

    test('notification routes', () {
      expect(
        ClientRoutes.attendanceApprovalForNotification('ATTENDANCE_WEEK_READY', {'period': 'WEEK', 'from': '2026-12-14'}),
        '/client/attendance/approval?period=week&from=2026-12-14',
      );
      expect(
        ClientRoutes.attendanceApprovalForNotification('ATTENDANCE_MONTH_READY', {'from': '2026-11-01'}),
        '/client/attendance/approval?period=month&month=2026-11',
      );
      expect(
        ClientRoutes.attendanceApprovalForNotification('ATTENDANCE_APPROVAL_REMINDER', {'period': 'MONTH', 'from': '2026-11-01'}),
        '/client/attendance/approval?period=month&month=2026-11',
      );
      expect(ClientRoutes.attendanceApprovalForNotification('STAFF_CHECKED_IN', const {}), isNull);
    });
  });
}
