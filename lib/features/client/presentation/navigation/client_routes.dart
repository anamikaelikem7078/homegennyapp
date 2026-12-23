/// Client module route paths.
abstract final class ClientRoutes {
  static const String root = '/client';
  static const String dashboard = '/client/dashboard';
  static const String staff = '/client/staff';
  static const String payments = '/client/payments';
  static const String notifications = '/client/notifications';
  static const String profile = '/client/profile';

  // Dashboard
  static const String assignedStaff = '/client/assigned-staff';
  static const String attendanceSummary = '/client/attendance-summary';
  static const String pendingPayment = '/client/pending-payment';

  // Staff
  static String staffProfile(String id) => '/client/staff/$id';
  static String staffExperience(String id) => '/client/staff/$id/experience';
  static String staffSkills(String id) => '/client/staff/$id/skills';
  static String staffAttendance(String id) => '/client/staff/$id/attendance';
  static String staffPerformance(String id) => '/client/staff/$id/performance';
  static String staffLiveMap(String id) => '/client/staff/$id/location';

  // Attendance
  static const String attendanceToday = '/client/attendance/today';
  static const String attendanceHistory = '/client/attendance/history';
  static const String attendanceRaiseIssue = '/client/attendance/raise-issue';
  // `?status=ALL` opens every day instead of the waiting ones.
  static const String confirmDays = '/client/attendance/confirm';
  static const String musterRoll = '/client/attendance/muster-roll';

  /// Weekly / monthly approval cards. `?period=week&from=YYYY-MM-DD` or
  /// `?period=month&month=YYYY-MM`; without them the last finished week.
  static const String attendanceApproval = '/client/attendance/approval';
  static String attendanceApprovalFor({required bool month, String? anchor}) {
    final q = <String, String>{
      'period': month ? 'month' : 'week',
      if (anchor != null && anchor.isNotEmpty) (month ? 'month' : 'from'): anchor,
    };
    return Uri(path: attendanceApproval, queryParameters: q).toString();
  }

  /// Where an attendance-approval notification opens
  /// (`ATTENDANCE_WEEK_READY`, `ATTENDANCE_MONTH_READY`,
  /// `ATTENDANCE_APPROVAL_REMINDER`, `ATTENDANCE_APPROVED_BY_RM`), from its
  /// `payload { period, from, to, placement_ids }`. Null for other templates.
  static String? attendanceApprovalForNotification(String template, Map<String, dynamic> payload) {
    const templates = {
      'ATTENDANCE_WEEK_READY',
      'ATTENDANCE_MONTH_READY',
      'ATTENDANCE_APPROVAL_REMINDER',
      'ATTENDANCE_APPROVED_BY_RM',
    };
    if (!templates.contains(template)) return null;
    final period = '${payload['period'] ?? ''}'.toUpperCase();
    final month = template == 'ATTENDANCE_MONTH_READY' || period == 'MONTH';
    final from = payload['from'] is String ? payload['from'] as String : null;
    if (month) {
      return attendanceApprovalFor(month: true, anchor: from != null && from.length >= 7 ? from.substring(0, 7) : null);
    }
    return attendanceApprovalFor(month: false, anchor: from);
  }

  // Payments
  static const String invoice = '/client/payments/invoice';
  static const String paymentHistory = '/client/payments/history';
  static const String paymentGateway = '/client/payments/gateway';
  static String downloadInvoice(String id) => '/client/payments/invoice/$id/download';
  static const String paymentStatus = '/client/payments/status';

  // Complaint
  static const String complaintRaise = '/client/complaint/raise';
  static const String complaintHistory = '/client/complaint/history';

  // Replacement
  static const String replacementRequest = '/client/replacement/request';
  static const String replacementStatus = '/client/replacement/status';

  // Staff requests
  static const String staffRequests = '/client/staff-requests';
  static const String staffRequestNew = '/client/staff-requests/new';
  static String staffRequestDetail(String id) => '/client/staff-requests/$id';

  // Daily care (per placement)
  static String careHome(String pid) => '/client/care/$pid';
  static String carePlan(String pid) => '/client/care/$pid/plan';
  static String careHistory(String pid) => '/client/care/$pid/history';
  static String careGallery(String pid) => '/client/care/$pid/gallery';
  static String careScore(String pid) => '/client/care/$pid/score';
  static String careAudit(String pid) => '/client/care/$pid/audit';
  static String menu(String pid) => '/client/care/$pid/menu';
  static String meals(String pid) => '/client/care/$pid/meals';
  static const String foodProfile = '/client/food-profile';
  static String instructions(String pid) => '/client/care/$pid/instructions';
  static String instructionNew(String pid) => '/client/care/$pid/instructions/new';

  // Profile
  static const String personalDetails = '/client/profile/personal';
  static const String address = '/client/profile/address';
  static const String paymentDetails = '/client/profile/payment-details';
  static const String settings = '/client/settings';
  static const String help = '/client/help';

  static const List<String> tabRoutes = [
    dashboard,
    staff,
    payments,
    notifications,
    profile,
  ];
}
