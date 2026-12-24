import '../../../../core/onboarding/onboarding_models.dart';

/// Pipeline stage status.
enum PipelineStageStatus { completed, current, pending }

/// Document approval status.
enum DocumentApprovalStatus { pending, approved, rejected }

/// Agreement status.
/// `notIssued`: the office has not prepared an agreement for this person yet.
enum AgreementStatus { notIssued, pending, signed, expired }

/// Video certification status.
enum VideoCertStatus { pending, uploaded, approved, rejected }

/// Staff task model — matches the `todayTasks` items embedded in
/// `GET /staff/dashboard` exactly (the backend has no separate task-list
/// schema; this is the entirety of what's tracked per task).
class StaffTask {
  const StaffTask({
    required this.id,
    required this.title,
    required this.done,
  });

  final String id;
  final String title;
  final bool done;
}

/// Pipeline stage model.
class PipelineStage {
  const PipelineStage({
    required this.id,
    required this.title,
    required this.description,
    required this.status,
    required this.completedAt,
  });

  final String id;
  final String title;
  final String description;
  final PipelineStageStatus status;
  final String? completedAt;
}

/// Staff document model.
class StaffDocument {
  const StaffDocument({
    required this.id,
    required this.name,
    required this.type,
    required this.uploadedAt,
    required this.status,
    this.rejectionReason,
    this.fileUrl,
    this.side,
    this.uploadedAtIso,
  });

  final String id;
  final String name;
  final String type;
  final String uploadedAt;
  final DocumentApprovalStatus status;
  final String? rejectionReason;

  /// Where the uploaded file can be fetched (the server's `previewUrl`, else
  /// `downloadUrl`) — a path on our API, so it needs the bearer token.
  final String? fileUrl;

  /// [DocumentSide.front] / [DocumentSide.back] for two-sided documents
  /// (Aadhaar), when known: from the server, or remembered on this device
  /// at upload. See [documentSideLabels] for the fallback.
  final String? side;

  /// The raw upload time, to order the sides when [side] is unknown.
  final String? uploadedAtIso;

  StaffDocument copyWith({String? side}) => StaffDocument(
        id: id, name: name, type: type, uploadedAt: uploadedAt, status: status,
        rejectionReason: rejectionReason, fileUrl: fileUrl,
        side: side ?? this.side, uploadedAtIso: uploadedAtIso,
      );
}

/// Sides of a two-sided document.
abstract final class DocumentSide {
  static const front = 'Front';
  static const back = 'Back';
}

/// Document types uploaded as a front and a back (kept as two documents of
/// the same type, which is what the verification checks look for).
const kTwoSidedDocumentTypes = {'Aadhaar Card'};

bool isTwoSidedDocument(String type) => kTwoSidedDocumentTypes.contains(type);

/// "Front" / "Back" for each two-sided document in [docs], by id. A known
/// [StaffDocument.side] wins; the rest are ordered by upload time, oldest
/// first, and take the sides not already used (the app uploads the front
/// first).
Map<String, String> documentSideLabels(List<StaffDocument> docs) {
  final labels = <String, String>{};
  for (final type in kTwoSidedDocumentTypes) {
    final ofType = docs.where((d) => d.type == type).toList()
      ..sort((a, b) => (a.uploadedAtIso ?? '').compareTo(b.uploadedAtIso ?? ''));
    final unknown = <StaffDocument>[];
    for (final d in ofType) {
      if (d.side != null) {
        labels[d.id] = d.side!;
      } else {
        unknown.add(d);
      }
    }
    for (var i = 0; i < unknown.length; i++) {
      final used = labels.values.toSet();
      final next = !used.contains(DocumentSide.front)
          ? DocumentSide.front
          : !used.contains(DocumentSide.back)
              ? DocumentSide.back
              : (i.isEven ? DocumentSide.front : DocumentSide.back);
      labels[unknown[i].id] = next;
    }
  }
  return labels;
}

/// Training material type — matches the backend's uppercase enum exactly.
enum TrainingMaterialType { note, pdf, video }

/// One study-material item on a training batch — matches an entry of
/// `GET /training/mine`'s `batches[].materials[]` exactly.
class TrainingMaterial {
  const TrainingMaterial({
    required this.id,
    required this.type,
    required this.title,
    required this.createdAt,
    this.body,
    this.sizeBytes,
    this.viewUrl,
  });

  final String id;
  final TrainingMaterialType type;
  final String title;
  final String createdAt;
  /// Set only for [TrainingMaterialType.note] — the note text itself.
  final String? body;
  final int? sizeBytes;
  /// Relative (needs the Bearer header) or, once cloud storage is live, an
  /// absolute signed URL (needs none) — null for notes. Never cache this;
  /// re-fetch `/training/mine` for a fresh one each time it's opened.
  final String? viewUrl;
}

/// A quiz's state, driving its card entirely — never re-derive this from
/// dates on the client, the backend already accounts for `opensAt` etc.
enum TrainingQuizState { locked, scheduled, available, inProgress, underReview, passed, failed }

/// Score summary of a quiz's most recent graded attempt — matches
/// a quiz object's `lastResult` exactly (null until at least one attempt has
/// been graded).
class QuizLastResult {
  const QuizLastResult({
    required this.attemptId,
    required this.score,
    required this.maxScore,
    required this.passed,
    required this.gradedAt,
  });

  final String attemptId;
  final int score;
  final int maxScore;
  final bool passed;
  final String gradedAt;
}

/// One row of a quiz's `attempts[]` history — every past (and the current)
/// attempt, each with its own [attemptId] usable against the result endpoint.
class QuizAttemptSummary {
  const QuizAttemptSummary({
    required this.attemptId,
    required this.attemptNumber,
    required this.status,
    required this.score,
    required this.maxScore,
    required this.passed,
    required this.submittedAt,
    required this.gradedAt,
  });

  final String attemptId;
  final int attemptNumber;
  final String status;
  final int? score;
  final int? maxScore;
  final bool? passed;
  final String? submittedAt;
  final String? gradedAt;
}

/// A quiz on a training batch — matches `GET /training/mine`'s
/// `batches[].quizzes[]` item (also returned as-is by
/// `GET /training/quizzes/mine`) exactly. Drive the quiz card entirely off
/// [state]; never compute pass/fail or availability from dates on the phone.
class TrainingQuiz {
  const TrainingQuiz({
    required this.id,
    required this.batchId,
    required this.batchCode,
    required this.title,
    required this.questionCount,
    required this.totalPoints,
    required this.passMarks,
    required this.state,
    this.quizDate,
    this.opensAt,
    this.attemptId,
    this.rescheduleNote,
    this.lastResult,
    this.attempts = const [],
  });

  final String id;
  final String batchId;
  final String batchCode;
  final String title;
  final int questionCount;
  final int totalPoints;
  final int passMarks;
  final TrainingQuizState state;
  final String? quizDate;
  /// `LOCKED` → a plain `YYYY-MM-DD` date. `SCHEDULED` → a full ISO
  /// date-time. Null otherwise.
  final String? opensAt;
  final String? attemptId;
  final String? rescheduleNote;
  final QuizLastResult? lastResult;
  final List<QuizAttemptSummary> attempts;
}

/// One training batch a staff member is/was enrolled in — matches an entry
/// of `GET /training/mine`'s `batches[]` exactly. `startDate`/`endDate`/
/// `quizDate` are plain `YYYY-MM-DD` — show as-is, never parse into a UTC
/// `DateTime` (that can shift the displayed day).
class TrainingBatch {
  const TrainingBatch({
    required this.id,
    required this.batchCode,
    required this.series,
    required this.trainerName,
    required this.status,
    required this.startDate,
    required this.endDate,
    required this.enrolledAt,
    required this.materials,
    required this.quizzes,
    this.classroom,
    this.quizDate,
  });

  final String id;
  final String batchCode;
  final String series;
  final String trainerName;
  final String? classroom;
  final String status;
  final String startDate;
  final String endDate;
  final String? quizDate;
  final String enrolledAt;
  final List<TrainingMaterial> materials;
  final List<TrainingQuiz> quizzes;
}

/// Video-certification progress line ("Video certification 3/9 approved") —
/// matches `GET /training/mine`'s `videoCert` object exactly.
class TrainingVideoCertProgress {
  const TrainingVideoCertProgress({required this.approved, required this.required_});

  final int approved;
  final int required_;
}

/// The entire Training home screen in one call — matches
/// `GET /training/mine` exactly. `batches` is newest first; usually one, but
/// a re-trained staff member can have more.
class TrainingHome {
  const TrainingHome({
    required this.staffFullName,
    required this.staffCode,
    required this.series,
    required this.pipelineStage,
    required this.videoCert,
    required this.batches,
  });

  final String staffFullName;
  final String staffCode;
  final String series;
  final String pipelineStage;
  final TrainingVideoCertProgress videoCert;
  final List<TrainingBatch> batches;
}

/// A quiz question type — MCQ (pick one of [TrainingQuizQuestion.options]) or
/// free-text (answer-type, marked by the trainer on the web).
enum TrainingQuestionType { mcq, text }

/// One question of a started quiz attempt — matches
/// `POST /training/quizzes/:quizId/start`'s `questions[]` item exactly.
/// There is intentionally **no correct-answer field** here: the server never
/// sends it to the app, only the result endpoint reveals correctness.
class TrainingQuizQuestion {
  const TrainingQuizQuestion({
    required this.id,
    required this.questionText,
    required this.type,
    required this.orderIndex,
    required this.points,
    this.options,
  });

  final String id;
  final String questionText;
  final TrainingQuestionType type;
  final List<String>? options;
  final int orderIndex;
  final int points;
}

/// A started (or resumed) quiz attempt, with its questions — matches
/// `POST /training/quizzes/:quizId/start`'s response exactly.
class QuizAttemptStart {
  const QuizAttemptStart({
    required this.attemptId,
    required this.quizId,
    required this.status,
    required this.title,
    required this.totalPoints,
    required this.passMarks,
    required this.questions,
  });

  final String attemptId;
  final String quizId;
  final String status;
  final String title;
  final int totalPoints;
  final int passMarks;
  final List<TrainingQuizQuestion> questions;
}

/// One answer to submit — exactly one of [selectedOption] (MCQ, 0-based
/// index) / [answerText] (TEXT) should be set; leaving both unset marks the
/// question wrong (✘) server-side.
class TrainingQuizAnswer {
  const TrainingQuizAnswer({required this.questionId, this.selectedOption, this.answerText});

  final String questionId;
  final int? selectedOption;
  final String? answerText;

  Map<String, dynamic> toJson() => {
        'question_id': questionId,
        if (selectedOption != null) 'selected_option': selectedOption,
        if (answerText != null) 'answer_text': answerText,
      };
}

/// Immediate response to submitting a quiz attempt — matches
/// `POST /training/quizzes/attempts/:attemptId/submit`'s response exactly.
/// [score]/[passed] are null while [pendingReview] is true (an answer-type
/// question is awaiting the trainer's ✔/✘ on the web).
class QuizSubmitResult {
  const QuizSubmitResult({
    required this.attemptId,
    required this.state,
    required this.pendingReview,
    required this.maxScore,
    required this.passMarks,
    this.score,
    this.passed,
  });

  final String attemptId;
  final TrainingQuizState state;
  final bool pendingReview;
  final int? score;
  final int maxScore;
  final int passMarks;
  final bool? passed;
}

/// Per-question breakdown of a graded (or under-review) attempt — matches
/// `GET /training/quizzes/attempts/:attemptId/result`'s `questions[]` item
/// exactly. There is intentionally no field for which option was *correct* —
/// only which one the staff picked, and whether that was right.
class QuizResultQuestion {
  const QuizResultQuestion({
    required this.questionId,
    required this.questionText,
    required this.type,
    required this.points,
    required this.correct,
    required this.pointsAwarded,
    this.options,
    this.yourSelectedOption,
    this.yourAnswerText,
  });

  final String questionId;
  final String questionText;
  final TrainingQuestionType type;
  final List<String>? options;
  final int points;
  final int? yourSelectedOption;
  final String? yourAnswerText;
  final bool correct;
  final int pointsAwarded;
}

/// Full result of one quiz attempt — matches
/// `GET /training/quizzes/attempts/:attemptId/result` exactly. While the
/// attempt is still `UNDER_REVIEW`, [questions] comes back empty and
/// [score]/[passed] stay null.
class QuizResultDetail {
  const QuizResultDetail({
    required this.attemptId,
    required this.title,
    required this.state,
    required this.maxScore,
    required this.passMarks,
    required this.questions,
    this.score,
    this.passed,
    this.gradedAt,
  });

  final String attemptId;
  final String title;
  final TrainingQuizState state;
  final int? score;
  final int maxScore;
  final int passMarks;
  final bool? passed;
  final String? gradedAt;
  final List<QuizResultQuestion> questions;
}

/// Video certification prompt.
class VideoCertPrompt {
  const VideoCertPrompt({
    required this.id,
    required this.title,
    required this.instructions,
    required this.status,
    this.reviewNote,
  });

  final String id;
  final String title;
  final String instructions;
  final VideoCertStatus status;

  /// Why the trainer rejected the latest video, when they said (WP4.4).
  final String? reviewNote;
}

/// Agreement model.
/// One agreement as `GET /staff/agreement` lists it.
class StaffAgreementItem {
  const StaffAgreementItem({
    required this.id,
    required this.type,
    required this.status,
    this.signedAt,
  });

  final String id;

  /// Server type code: A1, A1_EOR, A2, A2_SOW, STAFF_ENGAGEMENT, …
  final String type;
  final AgreementStatus status;
  final String? signedAt;

  /// Plain-English name for [type].
  String get title => switch (type.toUpperCase()) {
        'A1' || 'A1_EOR' => 'Agreement with HomeGenny',
        'A2' => 'Work agreement with the family',
        'A2_SOW' => 'Scope of work with the family',
        'STAFF_ENGAGEMENT' => 'Engagement terms',
        _ => 'Agreement',
      };
}

/// The staff member's agreements (QA R9 / WP1.7). [status] is the overall
/// answer: signed when the server says `hasSigned`.
class StaffAgreement {
  const StaffAgreement({
    required this.id,
    required this.title,
    required this.content,
    required this.status,
    required this.signedAt,
    this.items = const [],
  });

  final String id;
  final String title;
  final String content;
  final AgreementStatus status;
  final String? signedAt;
  final List<StaffAgreementItem> items;
}

/// Deployment info model — matches `GET /staff/deployment` exactly. No
/// work-location coordinates, RM contact, or salary fields are returned by
/// the backend.
class DeploymentInfo {
  const DeploymentInfo({
    required this.hasActivePlacement,
    this.placementId,
    this.clientName,
    this.deploymentAddress,
    this.deploymentDate,
    this.trialStatus,
  });

  final bool hasActivePlacement;
  final String? placementId;
  final String? clientName;
  final String? deploymentAddress;
  final String? deploymentDate;
  final String? trialStatus;
}

/// Attendance record model — matches `GET /staff/attendance/history` item
/// shape exactly (staff-specific: snake_case in the wire format, lowercase
/// status values, no id/hours-worked field, includes a raw "lat,lng"
/// location string instead of the client module's structured fields).
class AttendanceRecord {
  const AttendanceRecord({
    required this.date,
    required this.status,
    this.checkIn,
    this.checkOut,
    this.location,
    this.clientStatus,
    this.clientNote,
    this.resolutionNote,
    this.visits = const [],
    this.workedMinutes,
    this.review,
    this.house,
  });

  /// The family's home this entry is for (WP4.4): staff at several houses see which.
  final String? house;

  /// Every check-in / check-out of the day (WP2.2): "check in again" adds one.
  final List<AttendanceVisit> visits;

  /// The visits added up; a break between two visits is not counted.
  final int? workedMinutes;

  /// APPROVED | PENDING (the RM reviews a far / no-location check-in) | REJECTED | FLAGGED.
  final String? review;
  bool get waitingForRm => review == 'PENDING' || review == 'FLAGGED';

  final String date;
  final String status; // "present" | "in_progress" | "absent"
  final String? checkIn;
  final String? checkOut;
  final String? location;

  /// The client's confirmation of the day: NOT_REQUIRED, PENDING, APPROVED,
  /// DEEMED, DISPUTED or APPROVED_PAPER.
  final String? clientStatus;

  /// The client's reason when they disputed the day.
  final String? clientNote;

  /// The RM's note once a disputed day was resolved.
  final String? resolutionNote;
}

/// One check-in / check-out pair of a day.
class AttendanceVisit {
  const AttendanceVisit({required this.checkIn, this.checkOut});
  final String checkIn;
  final String? checkOut;
}

/// Monthly attendance summary.
class MonthlyAttendance {
  const MonthlyAttendance({
    required this.month,
    required this.present,
    required this.absent,
    required this.late,
    required this.leave,
  });

  final String month;
  final int present;
  final int absent;
  final int late;
  final int leave;
}

/// One placement a salary/payslip period was earned from — matches an entry
/// of the `houses` array embedded in GET /staff/salary and
/// GET /staff/payslips items exactly.
class SalaryHouse {
  const SalaryHouse({
    required this.clientName,
    required this.placementType,
    required this.worked,
    required this.grossSalary,
  });

  final String clientName;
  final String placementType;
  final String worked;
  final double grossSalary;
}

/// One salary month — an entry of `awaiting_approval` in GET /staff/salary
/// and GET /staff/payslips (`{period_month, period_year}`), or the month a
/// "Salary slip ready" notification points at.
class SalaryPeriod {
  const SalaryPeriod(this.month, this.year, {this.incentive = 0, this.advanceRecovery = 0});

  final int month;
  final int year;
  /// Incentive for a month still being checked, ₹. Not part of the identity
  /// of the period.
  final double incentive;
  /// Advance to be recovered from a month still being checked, ₹.
  final double advanceRecovery;

  static const _monthNames = [
    '', 'January', 'February', 'March', 'April', 'May', 'June',
    'July', 'August', 'September', 'October', 'November', 'December',
  ];

  /// "November".
  String get monthName => month >= 1 && month <= 12 ? _monthNames[month] : '';

  /// "November 2026".
  String get label => '$monthName $year';

  /// The "$month-$year" payslip ref (see [Payslip.ref]).
  String get ref => '$month-$year';

  @override
  bool operator ==(Object other) => other is SalaryPeriod && other.month == month && other.year == year;

  @override
  int get hashCode => Object.hash(month, year);
}

/// Salary summary model — matches GET /staff/salary exactly (the `salary`
/// object, or `null` with a `message` when nothing is approved for the month
/// yet). [hasPayslips] is false in that case.
class SalarySummary {
  const SalarySummary({
    required this.hasPayslips,
    required this.month,
    required this.gross,
    required this.deductions,
    required this.net,
    required this.status,
    this.houses = const [],
    this.ref,
    this.emptyMessage,
    this.arrears = 0,
    this.arrearsNote,
    this.incentive = 0,
    this.incentiveNote,
    this.advanceRecovery = 0,
    this.advanceRecoveryNote,
    this.pendingHouses = 0,
    this.overtimeHours = 0,
    this.overtimeAmount = 0,
    this.awaitingApproval = const [],
    this.finalSettlements = const [],
  });

  final bool hasPayslips;
  final String month;
  final String gross;
  /// ESIC (including ESIC on an incentive) + PF. Does not include
  /// [advanceRecovery].
  final String deductions;
  /// As the server sent it. Already includes [arrears], [incentive] and
  /// [advanceRecovery]: never work it out from the other figures.
  final String net;
  final String status;
  final List<SalaryHouse> houses;
  /// "$periodMonth-$periodYear" — identifies this period for
  /// GET /staff/payslips/pdf, which takes month/year query params rather
  /// than a per-payslip id.
  final String? ref;
  /// Set (with [hasPayslips] false) when the server returns
  /// `{"salary": null, "message": "..."}` — a normal 200, not an error.
  /// Shown as is.
  final String? emptyMessage;
  /// Money owed from a corrected earlier invoice, ₹ — already inside [net].
  final double arrears;
  final String? arrearsNote;
  /// ₹, already added to [net].
  final double incentive;
  final String? incentiveNote;
  /// ₹, already taken off [net].
  final double advanceRecovery;
  final String? advanceRecoveryNote;
  /// How many of this month's clients Finance hasn't approved yet.
  final int pendingHouses;
  /// Overtime hours and pay (QA WP3.5) — already inside [gross].
  final double overtimeHours;
  final double overtimeAmount;
  /// Months Finance is still checking — not payslips yet.
  final List<SalaryPeriod> awaitingApproval;
  /// What is owed at the end of a placement (QA WP3.6), once Finance approved it.
  final List<FinalSettlement> finalSettlements;
}

/// One ended placement's final settlement, as GET /staff/salary sends it.
class FinalSettlement {
  const FinalSettlement({required this.clientName, required this.exitDate, required this.status, required this.amount, this.lines = const []});
  final String clientName;
  final String exitDate;
  /// APPROVED (being paid) or SETTLED.
  final String status;
  final double amount;
  final List<({String label, double amount})> lines;
}

/// GET /staff/payslips — the approved months plus the ones still being
/// checked by Finance.
class PayslipHistory {
  const PayslipHistory({required this.payslips, this.awaitingApproval = const []});

  final List<Payslip> payslips;
  final List<SalaryPeriod> awaitingApproval;
}

/// Payslip model — one row from GET /staff/payslips (one per month, newest
/// first), shaped exactly like the GET /staff/salary `salary` object. [ref]
/// is a synthetic "$month-$year" key — what GET /staff/payslips/pdf expects
/// as query params.
class Payslip {
  const Payslip({
    required this.ref,
    required this.month,
    required this.amount,
    required this.grossAmount,
    required this.deductionsAmount,
    required this.deductionBreakdown,
    required this.status,
    this.houses = const [],
    this.presentDays,
    this.arrears = 0,
    this.arrearsNote,
    this.incentive = 0,
    this.incentiveNote,
    this.incentiveEsic = 0,
    this.advanceRecovery = 0,
    this.advanceRecoveryNote,
    this.pendingHouses = 0,
  });

  final String ref;
  final String month;
  /// Net pay as the server sent it. Already includes [arrears], [incentive]
  /// and [advanceRecovery]: never work it out from the other figures.
  final String amount;
  final String grossAmount;
  /// ESIC + PF. Does not include [advanceRecovery].
  final String deductionsAmount;
  /// Money owed from a corrected earlier invoice, ₹ — already inside [amount].
  final double arrears;
  final String? arrearsNote;
  /// ₹, already added to [amount].
  final double incentive;
  final String? incentiveNote;
  /// ESIC charged on [incentive], ₹. Shown for information only.
  final double incentiveEsic;
  /// ₹, already taken off [amount].
  final double advanceRecovery;
  final String? advanceRecoveryNote;
  /// How many of this month's clients Finance hasn't approved yet.
  final int pendingHouses;
  /// Raw deduction line items (e.g. {"esic": 2.96, "pf": 47.38}) for the
  /// detail screen — keys are backend field names, title-cased for display.
  final Map<String, double> deductionBreakdown;
  final String status;
  final List<SalaryHouse> houses;
  final int? presentDays;
}

/// One entry of GET /me/advances `items`.
class StaffAdvance {
  const StaffAdvance({
    required this.id,
    required this.amount,
    required this.status,
    this.reason,
    this.instalments = 1,
    this.capExempt = false,
    this.recovered = 0,
    this.leftToRecover = 0,
    this.writtenOff = 0,
    this.paidAt,
    this.payoutMode,
    this.payoutRef,
    this.closeReason,
    this.createdAt,
  });

  final String id;
  final double amount;
  /// PENDING, APPROVED, PAID, REJECTED or CANCELLED.
  final String status;
  final String? reason;
  final int instalments;
  /// Earned wages paid early, created by Finance from a partial slip — not
  /// an advance the staff member asked for.
  final bool capExempt;
  final double recovered;
  final double leftToRecover;
  final double writtenOff;
  final String? paidAt;
  final String? payoutMode;
  final String? payoutRef;
  final String? closeReason;
  final String? createdAt;
}

/// GET /me/advances.
class StaffAdvances {
  const StaffAdvances({
    this.items = const [],
    this.balance = 0,
    this.canRequest = false,
    this.maxAmount = 0,
  });

  final List<StaffAdvance> items;
  /// Still to be recovered from salary, ₹.
  final double balance;
  /// False while an advance is open.
  final bool canRequest;
  /// The most that can be asked for, ₹.
  final double maxAmount;
}

/// One house of a partial slip (`lines[]` in GET /me/partial-slip).
class PartialSlipLine {
  const PartialSlipLine({
    required this.clientName,
    required this.worked,
    required this.gross,
    required this.esic,
    required this.pf,
    required this.net,
  });

  final String clientName;
  /// "15 of 30 days", "4 duties", "12 hours".
  final String worked;
  final double gross;
  final double esic;
  final double pf;
  final double net;
}

/// GET /me/partial-slip — a statement for part of a month, not a payment.
class PartialSlip {
  const PartialSlip({
    required this.staffName,
    required this.staffCode,
    required this.designation,
    required this.from,
    required this.to,
    required this.periodLabel,
    required this.grossSalary,
    required this.esicEmployee,
    required this.pfEmployee,
    required this.netSalary,
    this.lines = const [],
    this.alreadyPaidEarly = 0,
    this.advanceBalance = 0,
  });

  final String staffName;
  final String staffCode;
  final String designation;
  final String from;
  final String to;
  final String periodLabel;
  final List<PartialSlipLine> lines;
  final double grossSalary;
  final double esicEmployee;
  final double pfEmployee;
  final double netSalary;
  final double alreadyPaidEarly;
  final double advanceBalance;
}

/// Bank details model — matches GET /staff/bank-account's `bankAccount`
/// object exactly. The account number always comes back masked; saving new
/// details (PUT) always resets [verified] to false server-side.
class BankDetails {
  const BankDetails({
    required this.accountHolderName,
    required this.accountNumberMasked,
    required this.last4,
    required this.ifsc,
    required this.bankName,
    required this.verified,
    this.verifiedAt,
  });

  final String accountHolderName;
  final String accountNumberMasked;
  final String last4;
  final String ifsc;
  final String bankName;
  final bool verified;
  final String? verifiedAt;
}

/// Staff notification model. [type] can be an empty string on older rows
/// (no `type` sent by the backend) — treat that the same as an unknown type
/// and just show the text. [data] carries type-specific deep-link payload,
/// e.g. `{quizId, attemptId}` for the training-quiz types.
class StaffNotification {
  const StaffNotification({
    required this.id,
    required this.title,
    required this.message,
    required this.time,
    required this.isRead,
    required this.type,
    this.data,
  });

  final String id;
  final String title;
  final String message;
  final String time;
  final bool isRead;
  final String type;
  final Map<String, dynamic>? data;
}

/// Staff profile model — matches `GET /staff/profile` exactly. `role`,
/// `department`, `employeeId` (renamed `staffCode`), `joiningDate`,
/// `completionPercent`, and `avatarUrl` do not exist on the backend.
class StaffProfile {
  const StaffProfile({
    required this.id,
    required this.staffCode,
    required this.fullName,
    required this.mobile,
    required this.email,
    required this.series,
    required this.pipelineStage,
    this.address,
    this.dateOfBirth,
    this.staffApplicantId,
    this.assignedRmName,
    this.assignedRmPhone,
    this.gender,
    this.fatherOrHusbandName,
    this.city,
    this.area,
    this.pincode,
    this.emergencyContactName,
    this.emergencyContactMobile,
    this.languages = const [],
    this.alternatePhone,
    this.experienceYears,
    this.profileComplete = true,
    this.missing = const [],
    this.lockedFields = const [],
  });

  // Blank values arrive as `null` from `GET /staff/profile`; the String
  // fields below hold '' for them (shown as "Not added"), never demo data.
  final String id;
  final String staffCode;
  final String fullName;
  final String mobile;
  final String email;
  final String series;
  final String pipelineStage;
  final String? address;
  // The staff_applicants.id row — a different id from `id` (the user account
  // id) — required by every /video-cert/* call, which keys ownership on it.
  // Null only when the logged-in account has no linked staff record at all.
  final String? staffApplicantId;
  final String? dateOfBirth;
  // The RM HomeGenny assigned to this staff member — null until an admin/BM
  // assigns one (a fresh sign-up has none).
  final String? assignedRmName;
  final String? assignedRmPhone;

  /// MALE / FEMALE / OTHER.
  final String? gender;

  /// Printed on the client's monthly muster roll (Form XVI). Optional.
  final String? fatherOrHusbandName;
  final String? city;
  final String? area;
  final String? pincode;
  final String? emergencyContactName;
  final String? emergencyContactMobile;
  final List<String> languages;
  final String? alternatePhone;
  final int? experienceYears;
  final bool profileComplete;

  /// Server field names still to fill (`full_name`, `city`, …).
  final List<String> missing;

  /// Fields the staff member can no longer change after Submit —
  /// `full_name`, `date_of_birth`, `gender`, `series`. The RM changes them.
  final List<String> lockedFields;

  bool isLocked(String field) => lockedFields.contains(field);
}

/// `POST /staff/profile/submit` response (201).
class StaffProfileSubmitResult {
  const StaffProfileSubmitResult({
    required this.outcome,
    required this.onboarding,
    this.assignedRmName,
    this.message,
  });

  factory StaffProfileSubmitResult.fromJson(Map<String, dynamic> json) {
    final assigned = json['assigned'];
    return StaffProfileSubmitResult(
      outcome: json['outcome'] as String? ?? '',
      onboarding: OnboardingStatus.fromJson(json),
      assignedRmName: assigned is Map ? assigned['name'] as String? : null,
      message: json['message'] is String ? json['message'] as String : null,
    );
  }

  /// `ADVANCE_S2`, or `RESTRICTED` (show [message] and stop).
  final String outcome;

  /// `next_step`, `rm`, `pipeline_stage`… — the same as `GET /me/onboarding`.
  final OnboardingStatus onboarding;

  /// Null when no RM works in that city yet (`next_step: WAIT_FOR_RM`).
  final String? assignedRmName;
  final String? message;

  bool get isRestricted => outcome == 'RESTRICTED';
}

/// Dashboard summary model — matches `GET /staff/dashboard` exactly (flat
/// shape; `todayTasks` is server-hardcoded per the backend, not a per-user
/// task list yet, but is still real API data).
class StaffDashboardData {
  const StaffDashboardData({
    required this.staffCode,
    required this.fullName,
    required this.series,
    required this.pipelineStage,
    required this.completionPct,
    required this.assignedRmName,
    required this.assignedRmPhone,
    required this.todayTasks,
    this.profileComplete = true,
  });

  // `assignedRm` and `series` are null until real — held here as '' and
  // shown as "RM not assigned yet" / "—", never as a made-up value.
  final String staffCode;
  final String fullName;
  final String series;
  final String pipelineStage;
  final int completionPct;
  final String assignedRmName;
  final String assignedRmPhone;
  final List<StaffTask> todayTasks;
  final bool profileComplete;
}

/// Check-in/check-out result — matches the response shape of both
/// `POST /staff/attendance/check-in` and `POST /staff/attendance/check-out`.
class CheckInResult {
  const CheckInResult({
    required this.success,
    required this.attendanceId,
    required this.status,
    required this.timestamp,
    this.latitude,
    this.longitude,
    this.alreadyCheckedIn = false,
    this.placementId,
    this.clientName,
    this.distanceM,
    this.atHome,
    this.locationIntervalSec,
    this.worked,
    this.patientCheckinTaskId,
    this.review = 'APPROVED',
    this.holdReason,
    this.reviewMessage,
    this.visitNumber = 1,
    this.askPatientPhoto = true,
  });

  /// APPROVED, or PENDING while the RM reviews a check-in / check-out made
  /// away from the house or without a location (QA WP2.1).
  final String review;
  bool get waitingForRm => review == 'PENDING';

  /// FAR | NO_LOCATION | null.
  final String? holdReason;

  /// What the server says about the review, e.g. "You are 19.0 km from home.
  /// Your RM will review this check-in."
  final String? reviewMessage;

  /// Which visit of the day this check-in is (2 = "check in again").
  final int visitNumber;

  /// The patient photo is asked once a day, not on a second visit (WP2.2).
  final bool askPatientPhoto;

  /// The day's "Photo of the patient" task, created at check-in. Null when
  /// already checked in (the task is in today's care list instead).
  final String? patientCheckinTaskId;

  final bool success;
  final String attendanceId;
  final String status; // "CHECKED_IN" | "CHECKED_OUT"
  final String timestamp;
  final double? latitude;
  final double? longitude;
  final bool alreadyCheckedIn;
  final String? placementId;
  final String? clientName;

  /// Metres between the GPS fix and the client's home pin (null when the
  /// client has no home pin or no GPS was sent).
  final int? distanceM;

  /// False when the staff member checked in away from the client's home —
  /// the RM is told; the app shows a warning.
  final bool? atHome;

  /// How often to send location while checked in (check-in only).
  final int? locationIntervalSec;

  /// Hours worked, e.g. "0 h 30 m" (check-out only).
  final String? worked;
}

/// One house the staff member can check in at today (`GET /staff/placements`).
class StaffPlacementOption {
  const StaffPlacementOption({
    required this.placementId,
    required this.clientName,
    required this.today,
    this.address,
    this.homeLat,
    this.homeLng,
    this.placementType,
    this.visitType,
    this.liveIn = false,
  });

  final String placementId;
  final String clientName;
  final String? address;

  /// The client's home pin; null when the client hasn't set one.
  final double? homeLat;
  final double? homeLng;
  final String? placementType; // PERMANENT | TEMPORARY
  final String? visitType; // REGULAR | ONE_TIME

  /// 24×7 live-in or relief: the shift stays open until check-out, across
  /// days (up to 31).
  final bool liveIn;

  /// NOT_CHECKED_IN | CHECKED_IN | CHECKED_OUT
  final String today;

  bool get hasHome => homeLat != null && homeLng != null;
}

/// Where the staff member can check in today, and the location interval.
class StaffPlacementsToday {
  const StaffPlacementsToday({
    required this.date,
    required this.placements,
    this.checkedInAt,
    this.locationIntervalSec = 300,
  });

  final String date;

  /// The placement with an open shift right now, or null.
  final String? checkedInAt;
  final int locationIntervalSec;
  final List<StaffPlacementOption> placements;

  bool get isCheckedIn => checkedInAt != null;
}

/// A GPS point queued for `POST /staff/attendance/location`.
class LocationPoint {
  const LocationPoint({
    required this.latitude,
    required this.longitude,
    required this.recordedAt,
    this.accuracy,
    this.battery,
  });

  final double latitude;
  final double longitude;
  final DateTime recordedAt;
  final double? accuracy;

  /// Phone battery 0–100 at the time of the fix (WP4.3); the family map shows it.
  final int? battery;

  Map<String, dynamic> toJson() => {
        'latitude': latitude,
        'longitude': longitude,
        if (accuracy != null) 'accuracy': accuracy!.round(),
        if (battery != null) 'battery': battery,
        'recorded_at': recordedAt.toUtc().toIso8601String(),
      };

  static LocationPoint? fromJson(Map<dynamic, dynamic> json) {
    final lat = (json['latitude'] as num?)?.toDouble();
    final lng = (json['longitude'] as num?)?.toDouble();
    final at = DateTime.tryParse(json['recorded_at'] as String? ?? '');
    if (lat == null || lng == null || at == null) return null;
    return LocationPoint(
      latitude: lat,
      longitude: lng,
      recordedAt: at,
      accuracy: (json['accuracy'] as num?)?.toDouble(),
      battery: (json['battery'] as num?)?.toInt(),
    );
  }
}

/// Response of `POST /staff/attendance/location`.
class LocationUploadResult {
  const LocationUploadResult({required this.accepted, required this.dropped, this.nextInSec});

  final int accepted;
  final int dropped;
  final int? nextInSec;
}

