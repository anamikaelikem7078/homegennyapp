import 'package:flutter_test/flutter_test.dart';
import 'package:homegennyapp/features/staff/data/repositories/staff_repository_impl.dart';
import 'package:homegennyapp/features/staff/domain/models/staff_models.dart';

AttendanceRecord _day(String date, String status) => AttendanceRecord(date: date, status: status);

void main() {
  group('monthly attendance from history (live builds)', () {
    test('counts only the asked month, one entry per day', () {
      final m = StaffRepositoryImpl.monthlyFromHistory([
        _day('2026-12-22', 'in_progress'),
        _day('2026-12-21', 'present'),
        _day('2026-12-21', 'present'), // same day twice
        _day('2026-12-20', 'absent'),
        _day('2026-11-30', 'present'), // previous month
      ], '2026-12');

      expect(m.month, 'December 2026');
      expect(m.present, 2);
      expect(m.absent, 1);
      expect(m.late, 0);
      expect(m.leave, 0);
    });

    test('an empty month is all zeros, not demo numbers', () {
      final m = StaffRepositoryImpl.monthlyFromHistory(const [], '2027-01');
      expect(m.month, 'January 2027');
      expect(m.present + m.absent + m.late + m.leave, 0);
    });
  });
}
