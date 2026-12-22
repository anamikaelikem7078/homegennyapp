/// API endpoint and header constants.
abstract final class ApiConstants {
  static const String baseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'https://homegenny.com/api/v1',
  );

  // Auth
  static const String authLogin = '/auth/login';
  // Mobile + OTP sign-in / sign-up — the only way app users log in. (The old
  // `/auth/register/*` endpoints still exist for old app versions; this app
  // must not call them. `/auth/verify-otp` is password reset only.)
  static const String authOtpSend = '/auth/otp/send';
  static const String authOtpVerify = '/auth/otp/verify';
  static const String authRefreshToken = '/auth/refresh';
  static const String authForgotPassword = '/auth/forgot-password';
  static const String authResetPassword = '/auth/reset-password';
  static const String authChangePassword = '/auth/change-password';
  static const String authLogout = '/auth/logout';
  static const String userProfile = '/user/profile';
  static const String appVersion = '/app/version';

  // Staff
  static const String staffDashboard = '/staff/dashboard';
  static const String staffTasks = '/staff/tasks/today';
  static const String staffPipeline = '/staff/pipeline';
  static const String staffProfile = '/staff/profile';
  static const String staffProfileSubmit = '/staff/profile/submit';
  static const String staffDocuments = '/staff/documents';
  static String staffDocument(String id) => '/staff/documents/$id';
  static const String staffTraining = '/staff/training';

  // Staff training — study material + quizzes (GET /training/mine is the
  // whole home screen in one call; quiz endpoints are keyed by quiz id to
  // start, then by attempt id for submit/result, per the backend contract).
  static const String trainingMine = '/training/mine';
  static const String trainingQuizzesMine = '/training/quizzes/mine';
  static String trainingQuizStart(String quizId) => '/training/quizzes/$quizId/start';
  static String trainingAttemptQuestions(String attemptId) =>
      '/training/quizzes/attempts/$attemptId/questions';
  static String trainingAttemptSubmit(String attemptId) =>
      '/training/quizzes/attempts/$attemptId/submit';
  static String trainingAttemptResult(String attemptId) =>
      '/training/quizzes/attempts/$attemptId/result';

  static const String staffVideoCert = '/staff/video-certification';
  static const String staffAgreement = '/staff/agreement';
  static const String staffDeployment = '/staff/deployment';
  static const String staffAttendance = '/staff/attendance';
  static const String staffAttendanceCheckIn = '/staff/attendance/check-in';
  static const String staffAttendanceCheckOut = '/staff/attendance/check-out';
  static const String staffAttendanceHistory = '/staff/attendance/history';
  static const String staffAttendanceLocation = '/staff/attendance/location';
  static const String staffPlacements = '/staff/placements';
  static const String staffSalary = '/staff/salary';
  static const String staffPayslips = '/staff/payslips';
  static const String staffPayslipPdf = '/staff/payslips/pdf';
  static const String staffBankAccount = '/staff/bank-account';
  static const String staffNotifications = '/staff/notifications';
  static const String meAdvances = '/me/advances';
  static const String mePartialSlip = '/me/partial-slip';
  static const String mePartialSlipPrint = '/me/partial-slip/print';

  // RM — verified against live Swagger JSON (/api/docs-json), not just
  // backend source, since the two occasionally disagree (e.g. placement
  // confirm exists live but was absent from the local backend checkout).
  static const String rmDashboard = '/rm/dashboard';
  static const String rmKanban = '/rm/kanban';
  static const String rmIntake = '/rm/intake';
  static String rmPipelineAdvance(String staffId) => '/rm/pipeline/$staffId/advance';
  static const String rmTrials = '/rm/trials';
  static const String rmDeferred = '/rm/deferred';
  static String rmDeferredResume(String staffId) => '/rm/deferred/$staffId/resume';
  static const String rmTerminal = '/rm/terminal';
  static const String rmIncidents = '/rm/incidents';
  static const String rmShifts = '/rm/shifts';
  static String rmShiftReview(String id) => '/rm/shifts/$id/review';
  static const String rmUpgrades = '/rm/upgrades';
  static const String rmRequests = '/rm/requests';
  static String rmRequestAccept(String type, String id) => '/rm/requests/$type/$id/accept';
  static const String rmLocations = '/rm/locations';
  static const String rmAttendance = '/rm/attendance';
  static String rmInvoicePreview(String staffId) => '/rm/attendance/$staffId/invoice-preview';
  static String rmGenerateInvoice(String staffId) => '/rm/attendance/$staffId/generate-invoice';

  // Placements
  static const String placements = '/placements';
  static String placementConfirm(String id) => '/placements/$id/confirm';
  static String placementExit(String id) => '/placements/$id/exit';
  static const String placementsCalculateWage = '/placements/calculate-wage';

  // Verification (S2)
  static const String verificationAadhaarGenerateOtp = '/verification/aadhaar/generate-otp';
  static const String verificationAadhaarVerifyOtp = '/verification/aadhaar/verify-otp';
  static const String verificationDl = '/verification/dl';
  static String verificationEchallan(String dlNumber) => '/verification/echallan/$dlNumber';
  static String verificationPvSubmit(String staffId) => '/verification/pv/submit/$staffId';
  static String verificationPvClose(String staffId) => '/verification/pv/$staffId/close';
  static String verificationMedicalSubmit(String staffId) => '/verification/medical/submit/$staffId';
  static String verificationStatus(String staffId) => '/verification/$staffId';

  // Assessments (S2.5)
  static const String assessments = '/assessments';
  static const String assessmentsCreate = '/assessments/create';
  static const String assessmentsSubmit = '/assessments/submit';
  static String assessmentsUpdate(String id) => '/assessments/update/$id';
  static String assessmentDetail(String id) => '/assessments/$id';

  // Agreements + SOW (S4)
  static const String agreements = '/agreements';
  static const String agreementsSendOtp = '/agreements/esign/send-otp';
  static const String agreementsVerifyOtp = '/agreements/esign/verify-otp';
  static String agreementSign(String id) => '/agreements/$id/sign';
  static String agreementGeneratePdf(String id) => '/agreements/$id/generate-pdf';
  static const String sow = '/sow';
  static String sowDetail(String id) => '/sow/$id';
  static String sowSend(String id) => '/sow/$id/send';
  static String sowAmend(String id) => '/sow/$id/amend';
  static const String indemnity = '/indemnity';
  static String indemnityDetail(String id) => '/indemnity/$id';

  // Video certification (S3)
  static String videoCertPrompts(String series) => '/video-cert/prompts/$series';
  static const String videoCertViewUrl = '/video-cert/view-url';
  static const String videoCertUploadUrl = '/video-cert/upload-url';
  static const String videoCertVerifyHash = '/video-cert/verify-hash';
  static const String videoCertFinalize = '/video-cert/finalize';
  static String videoCertList(String staffId) => '/video-cert/list/$staffId';

  // Finance (client picker for placements)
  static const String financeCustomers = '/finance/customers';

  // Client
  static const String clientDashboard = '/client/dashboard';
  // "Today at home": every placed staff member's day + open requests.
  static const String clientSnapshot = '/client/snapshot';
  static String clientStaffProfile(String id) => '/client/staff/$id/profile';
  static const String clientAssignedStaff = '/client/assigned-staff';
  static const String clientAttendanceToday = '/client/attendance/today';
  static const String clientAttendanceHistory = '/client/attendance/history';
  static const String clientAttendanceRaiseIssue = '/client/attendance/raise-issue';
  static const String clientInvoice = '/client/payments/invoice';
  static const String clientInvoices = '/client/invoices';
  static String clientInvoiceDetail(String id) => '/client/invoices/$id';
  static String clientInvoiceDownload(String invoiceId) => '/client/invoices/download?id=$invoiceId';
  static const String clientPaymentHistory = '/client/payments/history';
  // Same path serves GET (list the client's complaints) and POST (file one).
  static const String clientComplaints = '/client/complaints';
  // Same path serves GET (list past requests) and POST (file a new one).
  static const String clientReplacements = '/client/replacements';
  static const String clientNotifications = '/client/notifications';
  /// Staff and families mark their own alert read (QA R1).
  static String notificationRead(String id) => '/notifications/in-app/$id/read';
  static const String clientProfile = '/client/profile';
  // Staff requests: GET lists the client's own, POST raises a new one.
  static const String clientStaffRequests = '/client/staff-requests';
  static String clientStaffRequest(String id) => '/client/staff-requests/$id';
  static String clientStaffRequestSelect(String id) => '/client/staff-requests/$id/select';
  static String clientStaffRequestRejectShortlist(String id) =>
      '/client/staff-requests/$id/reject-shortlist';
  static String clientStaffRequestCancel(String id) => '/client/staff-requests/$id/cancel';

  // Live staff location (shared only while the staff member is checked in)
  static String clientStaffLocation(String staffId) => '/client/staff/$staffId/location';
  static const String clientHomeLocation = '/client/home-location';

  // Maps
  static const String mapsGeocode = '/maps/geocode';
  static const String mapsReverseGeocode = '/maps/reverse-geocode';

  /// Scheme+host(+port) of [baseUrl], with no path — for prefixing a
  /// relative `viewUrl` (which already starts with `/api/v1/...`) returned
  /// by a training material, so it isn't double-prefixed with `/api/v1`.
  static String get apiOrigin {
    final uri = Uri.parse(baseUrl);
    return Uri(scheme: uri.scheme, host: uri.host, port: uri.hasPort ? uri.port : null).toString();
  }

  /// The public website (privacy policy, delete-account page).
  static const String websiteUrl = String.fromEnvironment(
    'WEBSITE_URL',
    defaultValue: 'https://homegenny.com',
  );
  static String get privacyPolicyUrl => '$websiteUrl/privacy';

  /// `GET` / `POST` / `DELETE` — the signed-in person's own deletion request.
  static const String myAccountDeletion = '/me/account-deletion';

  static const String headerAuthorization = 'Authorization';
  static const String headerContentType = 'Content-Type';
  static const String headerAccept = 'Accept';
  /// Names this client to the server, which refuses office logins from the
  /// app with it (QA R12): office work is on the website.
  static const String headerClient = 'X-HG-Client';
  static const String clientMobileApp = 'mobile-app';
  static const String contentTypeJson = 'application/json';
  static const String bearerPrefix = 'Bearer ';
}
