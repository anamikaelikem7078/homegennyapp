import 'package:flutter_test/flutter_test.dart';
import 'package:homegennyapp/features/staff/data/models/staff_dtos.dart';

void main() {
  group('salary lines', () {
    test('/staff/salary: new lines decode and net is the server figure', () {
      final s = StaffDtoCodec.decodeSalarySummary({
        'salary': {
          'period_month': 11,
          'period_year': 2026,
          'gross_salary': 10000,
          'total_deductions': 100,
          'incentive': 500,
          'incentive_note': 'Festival',
          'advance_recovery': 1000,
          'advance_recovery_note': 'Advance of 5 Oct',
          'net_salary': 9400,
          'status': 'PENDING',
        },
        'awaiting_approval': [
          {'period_month': 10, 'period_year': 2026, 'incentive': 200, 'advance_recovery': 300},
        ],
      });

      expect(s.incentive, 500);
      expect(s.incentiveNote, 'Festival');
      expect(s.advanceRecovery, 1000);
      expect(s.advanceRecoveryNote, 'Advance of 5 Oct');
      expect(s.net, contains('9,400'));
      expect(s.awaitingApproval.single.incentive, 200);
      expect(s.awaitingApproval.single.advanceRecovery, 300);
    });

    test('an awaiting month with extras is still the same period', () {
      final s = StaffDtoCodec.decodeSalarySummary({
        'salary': null,
        'awaiting_approval': [
          {'period_month': 10, 'period_year': 2026, 'incentive': 200},
        ],
      });

      expect(s.awaitingApproval.single.ref, '10-2026');
      expect(s.awaitingApproval.single.incentive, 200);
    });

    test('/staff/payslips: camelCase rows decode', () {
      final p = StaffDtoCodec.decodePayslip({
        'periodMonth': 11,
        'periodYear': 2026,
        'grossSalary': 10000,
        'totalDeductions': 100,
        'incentive': 500,
        'incentiveEsic': 4,
        'advanceRecovery': 1000,
        'netSalary': 9400,
        'status': 'PAID',
      });

      expect(p.ref, '11-2026');
      expect(p.grossAmount, contains('10,000'));
      expect(p.amount, contains('9,400'));
      expect(p.incentive, 500);
      expect(p.incentiveEsic, 4);
      expect(p.advanceRecovery, 1000);
    });

    test('older rows with none of the new fields read as zero', () {
      final p = StaffDtoCodec.decodePayslip({
        'period_month': 11,
        'period_year': 2026,
        'gross_salary': 10000,
        'net_salary': 10000,
      });

      expect(p.incentive, 0);
      expect(p.advanceRecovery, 0);
    });
  });

  group('advances', () {
    test('decodes the list and its totals', () {
      final a = StaffDtoCodec.decodeAdvances({
        'items': [
          {
            'id': 'a1',
            'amount': '5000.00',
            'status': 'PAID',
            'reason': 'School fees',
            'instalments': 3,
            'cap_exempt': true,
            'recovered': 3000,
            'left_to_recover': 2000,
            'written_off': 0,
            'paid_at': '2026-10-05',
            'payout_mode': 'UPI',
            'payout_ref': 'R1',
            'close_reason': null,
            'created_at': '2026-10-01',
          },
        ],
        'balance': 2000,
        'can_request': false,
        'max_amount': 14000,
      });

      expect(a.balance, 2000);
      expect(a.canRequest, isFalse);
      expect(a.maxAmount, 14000);
      final item = a.items.single;
      expect(item.amount, 5000);
      expect(item.capExempt, isTrue);
      expect(item.leftToRecover, 2000);
      expect(item.instalments, 3);
    });
  });

  group('partial slip', () {
    test('decodes staff, lines and totals', () {
      final s = StaffDtoCodec.decodePartialSlip({
        'partial': true,
        'staff': {'name': 'Asha', 'code': 'S1', 'designation': 'Caregiver'},
        'from': '2026-11-01',
        'to': '2026-11-15',
        'period_label': '1–15 Nov 2026',
        'lines': [
          {'client_name': 'Mr. A', 'worked': '15 of 30 days', 'gross': 7000, 'esic': 53, 'pf': 450, 'net': 6497},
        ],
        'gross_salary': 7000,
        'esic_employee': 53,
        'pf_employee': 450,
        'net_salary': 6497,
        'already_paid_early': 1000,
        'advance_balance': 2000,
      });

      expect(s.staffName, 'Asha');
      expect(s.periodLabel, '1–15 Nov 2026');
      expect(s.lines.single.worked, '15 of 30 days');
      expect(s.lines.single.net, 6497);
      expect(s.netSalary, 6497);
      expect(s.alreadyPaidEarly, 1000);
      expect(s.advanceBalance, 2000);
    });
  });
}
