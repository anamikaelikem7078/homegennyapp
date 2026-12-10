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

  static const List<String> tabRoutes = [
    dashboard,
    staff,
    payments,
    notifications,
    profile,
  ];
}
