/// Staff module route paths.
abstract final class StaffRoutes {
  static const String root = '/staff';
  static const String home = '/staff/home';
  static const String dashboard = '/staff/dashboard';
  static const String pipeline = '/staff/pipeline';
  static const String attendance = '/staff/attendance';
  static const String notifications = '/staff/notifications';
  static const String profile = '/staff/profile';

  // Home
  static const String tasksToday = '/staff/tasks/today';
  static const String profileCompletion = '/staff/profile/completion';

  // Pipeline
  static String pipelineStage(String id) => '/staff/pipeline/stage/$id';

  // Documents
  static const String documents = '/staff/documents';
  static const String documentsUpload = '/staff/documents/upload';
  static String documentDetail(String id) => '/staff/documents/$id';
  static String documentReupload(String id) => '/staff/documents/$id/reupload';

  // Training — material is opened with the TrainingMaterial passed via
  // `extra` (there is no single-material fetch endpoint); quiz is keyed by
  // quiz id, result by attempt id.
  static const String training = '/staff/training';
  static String trainingMaterial(String id) => '/staff/training/material/$id';
  static String trainingQuiz(String id) => '/staff/training/quiz/$id';
  static String trainingResult(String attemptId) => '/staff/training/result/$attemptId';

  // Video certification
  static const String videoCertification = '/staff/video-certification';
  static const String videoCertRecord = '/staff/video-certification/record';
  static const String videoCertPreview = '/staff/video-certification/preview';
  static const String videoCertUpload = '/staff/video-certification/upload';
  static String videoCertStatus(String id) =>
      '/staff/video-certification/status/$id';

  // Agreement
  static const String agreement = '/staff/agreement';
  static const String agreementSignature = '/staff/agreement/signature';
  static const String agreementStatus = '/staff/agreement/status';

  // Deployment
  static const String deployment = '/staff/deployment';

  // Attendance detail
  static const String checkIn = '/staff/attendance/check-in';
  static const String checkOut = '/staff/attendance/check-out';
  static const String attendanceHistory = '/staff/attendance/history';
  static const String monthlyAttendance = '/staff/attendance/monthly';

  // Salary
  static const String salary = '/staff/salary';
  /// Salary for one month — `?month=&year=` passed to GET /staff/salary.
  static String salaryFor(int month, int year) => '$salary?month=$month&year=$year';
  // Payslip refs look like "HR_PAYROLL:<uuid>" — percent-encoded since the
  // colon would otherwise sit unescaped in a path segment.
  static String payslip(String ref) => '/staff/salary/payslip/${Uri.encodeComponent(ref)}';
  static const String salaryHistory = '/staff/salary/history';
  static const String bankDetails = '/staff/salary/bank';
  static const String taxDeclaration = '/staff/salary/tax';
  static const String advances = '/staff/salary/advance';
  static const String advanceRequest = '/staff/salary/advance/request';
  static const String partialSlip = '/staff/salary/partial-slip';
  /// [from] and [to] are YYYY-MM-DD.
  static String partialSlipPrint(String from, String to) => '$partialSlip/print?from=$from&to=$to';

  // Daily care (caretaker)
  static const String careToday = '/staff/care/today';
  static const String careScore = '/staff/care/score';
  static String carePlan(String placementId) => '/staff/care/$placementId/plan';
  static String careReport(String placementId) => '/staff/care/$placementId/report';

  // Instructions from the family (every series)
  static const String instructions = '/staff/instructions';

  // "New from the family" — every client input, with Mark as read
  static const String clientUpdates = '/staff/client-updates';

  // Daily care (cook)
  static const String cookToday = '/staff/cook/today';
  static String cookRatings(String placementId) => '/staff/cook/$placementId/ratings';

  // Settings & help
  static const String settings = '/staff/settings';
  static const String settingsLanguage = '/staff/settings/language';
  static const String settingsTheme = '/staff/settings/theme';
  static const String settingsBiometric = '/staff/settings/biometric';
  static const String settingsPassword = '/staff/settings/password';
  static const String help = '/staff/help';

  static const List<String> tabRoutes = [
    home,
    pipeline,
    attendance,

    profile,
  ];
}
