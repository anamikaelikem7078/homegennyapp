import '../../../../core/utils/currency_formatter.dart';
import '../../../../core/utils/date_formatter.dart';
import '../../domain/models/staff_models.dart';

/// Staff module DTOs with JSON serialization and domain mapping.
abstract final class StaffDtoCodec {
  // ── Dashboard ── (matches GET /staff/dashboard exactly — flat, camelCase)
  static Map<String, dynamic> encodeDashboard(StaffDashboardData d) => {
        'staffCode': d.staffCode,
        'fullName': d.fullName,
        'series': d.series,
        'pipelineStage': d.pipelineStage,
        'completionPct': d.completionPct,
        'profileComplete': d.profileComplete,
        'assignedRm': d.assignedRmName.isEmpty
            ? null
            : {'name': d.assignedRmName, 'phone': d.assignedRmPhone},
        'todayTasks': d.todayTasks.map(encodeTask).toList(),
      };

  static StaffDashboardData decodeDashboard(Map<String, dynamic> json) {
    final rm = json['assignedRm'] as Map<String, dynamic>?;
    return StaffDashboardData(
      staffCode: json['staffCode'] as String? ?? '',
      fullName: json['fullName'] as String? ?? '',
      series: json['series'] as String? ?? '',
      pipelineStage: json['pipelineStage'] as String? ?? '',
      completionPct: (json['completionPct'] as num?)?.round() ?? 0,
      profileComplete: json['profileComplete'] as bool? ?? json['profile_complete'] as bool? ?? true,
      assignedRmName: rm?['name'] as String? ?? '',
      assignedRmPhone: rm?['phone'] as String? ?? '',
      todayTasks: ((json['todayTasks'] as List<dynamic>?) ?? [])
          .map((e) => decodeTask(e as Map<String, dynamic>))
          .toList(),
    );
  }

  // ── Profile ── (matches GET /staff/profile, and the PUT response, exactly;
  // a blank is `null` there)
  static Map<String, dynamic> encodeProfile(StaffProfile p) => {
        'id': p.id,
        'staffApplicantId': p.staffApplicantId,
        'staffCode': p.staffCode,
        'fullName': p.fullName,
        'mobile': p.mobile,
        'email': p.email,
        'series': p.series,
        'pipelineStage': p.pipelineStage,
        'address': p.address,
        'dateOfBirth': p.dateOfBirth,
        'gender': p.gender,
        'fatherOrHusbandName': p.fatherOrHusbandName,
        'city': p.city,
        'area': p.area,
        'pincode': p.pincode,
        'emergencyContactName': p.emergencyContactName,
        'emergencyContactMobile': p.emergencyContactMobile,
        'languages': p.languages,
        'alternatePhone': p.alternatePhone,
        'experienceYears': p.experienceYears,
        'profile_complete': p.profileComplete,
        'missing': p.missing,
        'locked_fields': p.lockedFields,
        'assignedRm': p.assignedRmName == null
            ? null
            : {'name': p.assignedRmName, 'phone': p.assignedRmPhone},
      };

  static StaffProfile decodeProfile(Map<String, dynamic> json) {
    final rm = json['assignedRm'] as Map<String, dynamic>?;
    List<String> strings(Object? v) => (v as List?)?.map((e) => e.toString()).toList() ?? const [];
    return StaffProfile(
        id: json['id'] as String? ?? '',
        staffApplicantId: json['staffApplicantId'] as String?,
        staffCode: json['staffCode'] as String? ?? '',
        fullName: json['fullName'] as String? ?? '',
        mobile: json['mobile'] as String? ?? '',
        email: json['email'] as String? ?? '',
        series: json['series'] as String? ?? '',
        pipelineStage: json['pipelineStage'] as String? ?? '',
        address: json['address'] as String?,
        dateOfBirth: json['dateOfBirth']?.toString(),
        gender: json['gender'] as String?,
        fatherOrHusbandName: (json['fatherOrHusbandName'] ?? json['father_or_husband_name']) as String?,
        city: json['city'] as String?,
        area: json['area'] as String?,
        pincode: json['pincode']?.toString(),
        emergencyContactName: json['emergencyContactName'] as String?,
        emergencyContactMobile: json['emergencyContactMobile']?.toString(),
        languages: strings(json['languages']),
        alternatePhone: json['alternatePhone']?.toString(),
        experienceYears: (json['experienceYears'] as num?)?.toInt(),
        profileComplete: json['profile_complete'] as bool? ?? true,
        missing: strings(json['missing']),
        lockedFields: strings(json['locked_fields']),
        assignedRmName: rm?['name'] as String?,
        assignedRmPhone: rm?['phone'] as String?,
      );
  }

  // ── Task ── (matches GET /staff/dashboard `todayTasks[]` item exactly —
  // hardcoded server-side per the backend, but decoded like any real field)
  static Map<String, dynamic> encodeTask(StaffTask t) => {
        'id': t.id, 'title': t.title, 'done': t.done,
      };

  static StaffTask decodeTask(Map<String, dynamic> json) => StaffTask(
        id: json['id'].toString(),
        title: json['title'] as String? ?? '',
        done: json['done'] as bool? ?? false,
      );

  // ── Pipeline ──
  static Map<String, dynamic> encodePipelineStage(PipelineStage s) => {
        'id': s.id, 'title': s.title, 'description': s.description,
        'status': s.status.name, 'completed_at': s.completedAt,
      };

  static PipelineStage decodePipelineStage(Map<String, dynamic> json) => PipelineStage(
        id: json['id'] as String,
        title: json['title'] as String,
        description: json['description'] as String,
        status: PipelineStageStatus.values.byName(json['status'] as String),
        completedAt: json['completed_at'] as String?,
      );

  // ── Document ──
  static Map<String, dynamic> encodeDocument(StaffDocument d) => {
        'id': d.id, 'name': d.name, 'type': d.type, 'uploaded_at': d.uploadedAt,
        'status': d.status.name, 'rejection_reason': d.rejectionReason,
        'file_url': d.fileUrl,
        'side': d.side,
        'uploaded_at_iso': d.uploadedAtIso,
      };

  /// Reads both GET /staff/documents items — camelCase, no `name`, a
  /// display status such as "Pending Verification", `rejectionRemark` — and
  /// the snake_case shape [encodeDocument] caches.
  static StaffDocument decodeDocument(Map<String, dynamic> json) {
    final type = json['type']?.toString() ?? 'Document';
    final uploaded = (json['uploaded_at'] ?? json['uploadedAt'])?.toString();
    final name = (json['name'] ?? json['documentName'] ?? type).toString();
    return StaffDocument(
      id: json['id'].toString(),
      name: name,
      side: decodeDocumentSide(json['side']?.toString() ?? name),
      uploadedAtIso: (json['uploaded_at_iso'] ?? json['uploadedAt'])?.toString(),
      type: type,
      uploadedAt: DateFormatter.day(uploaded),
      status: decodeDocumentStatus(json['status']?.toString()),
      rejectionReason: (json['rejection_reason'] ?? json['rejectionRemark'] ?? json['rejectionReason'])?.toString(),
      fileUrl: (json['file_url'] ?? json['previewUrl'] ?? json['downloadUrl'])?.toString(),
    );
  }

  /// "front"/"back" anywhere in a side or name ("Aadhaar Card - Back").
  static String? decodeDocumentSide(String? raw) {
    final s = (raw ?? '').toLowerCase();
    if (s.contains('back')) return DocumentSide.back;
    if (s.contains('front')) return DocumentSide.front;
    return null;
  }

  /// "Pending Verification" / "Verified" / "Approved" / "Rejected" (any
  /// case), or the enum name.
  static DocumentApprovalStatus decodeDocumentStatus(String? raw) {
    final s = (raw ?? '').toLowerCase();
    if (s.contains('reject')) return DocumentApprovalStatus.rejected;
    if (s.contains('pending') || s.contains('review') || s.isEmpty) return DocumentApprovalStatus.pending;
    // HR's own word for a checked document is "Valid" (the employee_documents status).
    if (s.contains('approv') || s.contains('verif') || s == 'valid' || s == 'active') return DocumentApprovalStatus.approved;
    return DocumentApprovalStatus.pending;
  }

  // ── Attendance ── (matches GET /staff/attendance/history `history[]` item
  // exactly — snake_case check_in/check_out, lowercase status)
  static Map<String, dynamic> encodeAttendance(AttendanceRecord r) => {
        'date': r.date, 'check_in': r.checkIn, 'check_out': r.checkOut,
        'status': r.status, 'location': r.location,
        'client_status': r.clientStatus, 'client_note': r.clientNote,
        'resolution_note': r.resolutionNote,
        'visits': [for (final v in r.visits) {'check_in': v.checkIn, 'check_out': v.checkOut}],
        'worked_minutes': r.workedMinutes,
        'review': r.review,
        'house': r.house,
      };

  static AttendanceRecord decodeAttendance(Map<String, dynamic> json) => AttendanceRecord(
        date: json['date'] as String? ?? '',
        checkIn: json['check_in'] as String?,
        checkOut: json['check_out'] as String?,
        status: json['status'] as String? ?? 'absent',
        location: json['location'] as String?,
        clientStatus: json['client_status'] as String?,
        clientNote: json['client_note'] as String?,
        resolutionNote: json['resolution_note'] as String?,
        visits: [
          for (final v in json['visits'] as List<dynamic>? ?? const [])
            if (v is Map && v['check_in'] is String)
              AttendanceVisit(checkIn: v['check_in'] as String, checkOut: v['check_out'] as String?),
        ],
        workedMinutes: (json['worked_minutes'] as num?)?.toInt(),
        house: json['house'] as String?,
        review: json['review'] as String?,
      );

  // ── Deployment ── (matches GET /staff/deployment exactly)
  static Map<String, dynamic> encodeDeployment(DeploymentInfo d) => {
        'hasActivePlacement': d.hasActivePlacement,
        'placementId': d.placementId,
        'clientName': d.clientName,
        'deploymentAddress': d.deploymentAddress,
        'deploymentDate': d.deploymentDate,
        'trialStatus': d.trialStatus,
      };

  static DeploymentInfo decodeDeployment(Map<String, dynamic> json) => DeploymentInfo(
        hasActivePlacement: json['hasActivePlacement'] as bool? ?? false,
        placementId: json['placementId'] as String?,
        clientName: json['clientName'] as String?,
        deploymentAddress: json['deploymentAddress'] as String?,
        deploymentDate: json['deploymentDate'] as String?,
        trialStatus: json['trialStatus'] as String?,
      );

  // ── Check-in / check-out result ── (matches both
  // POST /staff/attendance/check-in and .../check-out response exactly)
  static CheckInResult decodeCheckInResult(Map<String, dynamic> json) => CheckInResult(
        success: json['success'] as bool? ?? true,
        attendanceId: json['attendanceId'] as String? ?? '',
        status: json['status'] as String? ?? 'CHECKED_IN',
        timestamp: json['timestamp'] as String? ?? '',
        latitude: (json['latitude'] as num?)?.toDouble(),
        longitude: (json['longitude'] as num?)?.toDouble(),
        alreadyCheckedIn: json['already_checked_in'] as bool? ?? false,
        placementId: json['placement_id'] as String?,
        clientName: json['client_name'] as String?,
        distanceM: (json['distance_m'] as num?)?.round(),
        atHome: json['at_home'] as bool?,
        locationIntervalSec: (json['location_interval_sec'] as num?)?.toInt(),
        worked: json['worked'] as String?,
        patientCheckinTaskId: json['patient_checkin_task_id'] as String?,
        review: json['review'] as String? ?? 'APPROVED',
        holdReason: json['hold_reason'] as String?,
        reviewMessage: json['review_message'] as String?,
        visitNumber: (json['visit_number'] as num?)?.toInt() ?? 1,
        askPatientPhoto: json['ask_patient_photo'] as bool? ?? true,
      );

  // ── Where the staff member can check in today ── (GET /staff/placements)
  static StaffPlacementsToday decodePlacementsToday(Map<String, dynamic> json) => StaffPlacementsToday(
        date: json['date'] as String? ?? '',
        checkedInAt: json['checked_in_at'] as String?,
        locationIntervalSec: (json['location_interval_sec'] as num?)?.toInt() ?? 300,
        placements: [
          for (final raw in json['placements'] as List<dynamic>? ?? const [])
            if (raw is Map) _decodePlacementOption(Map<String, dynamic>.from(raw)),
        ],
      );

  static StaffPlacementOption _decodePlacementOption(Map<String, dynamic> json) {
    final home = json['home'] is Map ? json['home'] as Map : null;
    return StaffPlacementOption(
      placementId: json['placement_id'] as String? ?? '',
      clientName: json['client_name'] as String? ?? 'Client',
      address: json['address'] as String?,
      homeLat: (home?['lat'] as num?)?.toDouble(),
      homeLng: (home?['lng'] as num?)?.toDouble(),
      placementType: json['placement_type'] as String?,
      visitType: json['visit_type'] as String?,
      today: json['today'] as String? ?? 'NOT_CHECKED_IN',
      liveIn: json['live_in'] as bool? ?? false,
    );
  }

  static LocationUploadResult decodeLocationUpload(Map<String, dynamic> json) => LocationUploadResult(
        accepted: (json['accepted'] as num?)?.toInt() ?? 0,
        dropped: (json['dropped'] as num?)?.toInt() ?? 0,
        nextInSec: (json['next_in_sec'] as num?)?.toInt(),
      );

  // ── Notification ── (`type`/`data` are the newer training-quiz fields;
  // `type` can be absent on older rows — default to '' and let the UI treat
  // that like any other unrecognized type)
  static Map<String, dynamic> encodeNotification(StaffNotification n) => {
        'id': n.id, 'title': n.title, 'message': n.message,
        'time': n.time, 'is_read': n.isRead, 'type': n.type, 'data': n.data,
      };

  /// `GET /staff/notifications` sends `{id, title, body, read, sentAt, type, data}`;
  /// the saved copy uses `message` / `time` / `is_read`. Both are read (QA R1).
  static StaffNotification decodeNotification(Map<String, dynamic> json) =>
      StaffNotification(
        id: '${json['id'] ?? ''}',
        title: json['title'] as String? ?? '',
        message: json['message'] as String? ?? json['body'] as String? ?? '',
        time: json['time'] as String? ?? json['sentAt'] as String? ?? '',
        isRead: json['is_read'] as bool? ?? json['read'] as bool? ?? false,
        type: json['type'] as String? ?? '',
        data: switch (json['data']) {
          final Map<dynamic, dynamic> m => Map<String, dynamic>.from(m),
          _ => null,
        },
      );

  // ── Training / quiz ── (GET /training/mine, quiz start/submit/result —
  // see homegennyapp docs for the full contract. The server never sends the
  // correct answer to any of these; only the result endpoint reveals it)
  static TrainingMaterialType _decodeMaterialType(String? raw) => switch (raw) {
        'PDF' => TrainingMaterialType.pdf,
        'VIDEO' => TrainingMaterialType.video,
        _ => TrainingMaterialType.note,
      };

  static TrainingMaterial decodeTrainingMaterial(Map<String, dynamic> json) => TrainingMaterial(
        id: json['id'] as String? ?? '',
        type: _decodeMaterialType(json['type'] as String?),
        title: json['title'] as String? ?? '',
        createdAt: json['createdAt'] as String? ?? '',
        body: json['body'] as String?,
        sizeBytes: json['sizeBytes'] as int?,
        viewUrl: json['viewUrl'] as String?,
      );

  static TrainingQuizState decodeQuizState(String? raw) => switch (raw) {
        'LOCKED' => TrainingQuizState.locked,
        'SCHEDULED' => TrainingQuizState.scheduled,
        'AVAILABLE' => TrainingQuizState.available,
        'IN_PROGRESS' => TrainingQuizState.inProgress,
        'UNDER_REVIEW' => TrainingQuizState.underReview,
        'PASSED' => TrainingQuizState.passed,
        'FAILED' => TrainingQuizState.failed,
        _ => TrainingQuizState.locked,
      };

  static TrainingQuestionType decodeQuestionType(String? raw) =>
      raw == 'TEXT' ? TrainingQuestionType.text : TrainingQuestionType.mcq;

  static QuizLastResult? _decodeLastResult(Map<String, dynamic>? json) {
    if (json == null) return null;
    return QuizLastResult(
      attemptId: json['attemptId'] as String? ?? '',
      score: json['score'] as int? ?? 0,
      maxScore: json['maxScore'] as int? ?? 0,
      passed: json['passed'] as bool? ?? false,
      gradedAt: json['gradedAt'] as String? ?? '',
    );
  }

  static QuizAttemptSummary decodeAttemptSummary(Map<String, dynamic> json) => QuizAttemptSummary(
        attemptId: json['attemptId'] as String? ?? '',
        attemptNumber: json['attemptNumber'] as int? ?? 1,
        status: json['status'] as String? ?? '',
        score: json['score'] as int?,
        maxScore: json['maxScore'] as int?,
        passed: json['passed'] as bool?,
        submittedAt: json['submittedAt'] as String?,
        gradedAt: json['gradedAt'] as String?,
      );

  static TrainingQuiz decodeTrainingQuiz(Map<String, dynamic> json) => TrainingQuiz(
        id: json['id'] as String? ?? '',
        batchId: json['batchId'] as String? ?? '',
        batchCode: json['batchCode'] as String? ?? '',
        title: json['title'] as String? ?? '',
        questionCount: json['questionCount'] as int? ?? 0,
        totalPoints: json['totalPoints'] as int? ?? 0,
        passMarks: json['passMarks'] as int? ?? 0,
        state: decodeQuizState(json['state'] as String?),
        quizDate: json['quizDate'] as String?,
        opensAt: json['opensAt'] as String?,
        attemptId: json['attemptId'] as String?,
        rescheduleNote: json['rescheduleNote'] as String?,
        lastResult: _decodeLastResult(json['lastResult'] as Map<String, dynamic>?),
        attempts: decodeList(
          json['attempts'] as List<dynamic>? ?? [],
          decodeAttemptSummary,
        ),
      );

  static TrainingBatch decodeTrainingBatch(Map<String, dynamic> json) => TrainingBatch(
        id: json['id'] as String? ?? '',
        batchCode: json['batchCode'] as String? ?? '',
        series: json['series'] as String? ?? '',
        trainerName: json['trainerName'] as String? ?? '',
        classroom: json['classroom'] as String?,
        status: json['status'] as String? ?? '',
        startDate: json['startDate'] as String? ?? '',
        endDate: json['endDate'] as String? ?? '',
        quizDate: json['quizDate'] as String?,
        enrolledAt: json['enrolledAt'] as String? ?? '',
        materials: decodeList(
          json['materials'] as List<dynamic>? ?? [],
          decodeTrainingMaterial,
        ),
        quizzes: decodeList(
          json['quizzes'] as List<dynamic>? ?? [],
          decodeTrainingQuiz,
        ),
      );

  /// Matches `GET /training/mine` exactly — the entire Training home screen.
  static TrainingHome decodeTrainingHome(Map<String, dynamic> json) {
    final staff = json['staff'] as Map<String, dynamic>? ?? {};
    final videoCert = json['videoCert'] as Map<String, dynamic>? ?? {};
    return TrainingHome(
      staffFullName: staff['fullName'] as String? ?? '',
      staffCode: staff['staffCode'] as String? ?? '',
      series: staff['series'] as String? ?? '',
      pipelineStage: staff['pipelineStage'] as String? ?? '',
      videoCert: TrainingVideoCertProgress(
        approved: videoCert['approved'] as int? ?? 0,
        required_: videoCert['required'] as int? ?? 0,
      ),
      batches: decodeList(
        json['batches'] as List<dynamic>? ?? [],
        decodeTrainingBatch,
      ),
    );
  }

  static TrainingQuizQuestion decodeQuizQuestion(Map<String, dynamic> json) => TrainingQuizQuestion(
        id: json['id'] as String? ?? '',
        questionText: json['questionText'] as String? ?? '',
        type: decodeQuestionType(json['type'] as String?),
        options: (json['options'] as List<dynamic>?)?.cast<String>(),
        orderIndex: json['orderIndex'] as int? ?? 0,
        points: json['points'] as int? ?? 0,
      );

  /// Matches `POST /training/quizzes/:quizId/start`'s response exactly — no
  /// correct-answer field is ever present, by design.
  static QuizAttemptStart decodeQuizAttemptStart(Map<String, dynamic> json) => QuizAttemptStart(
        attemptId: json['id'] as String? ?? '',
        quizId: json['quizId'] as String? ?? '',
        status: json['status'] as String? ?? '',
        title: json['title'] as String? ?? '',
        totalPoints: json['totalPoints'] as int? ?? 0,
        passMarks: json['passMarks'] as int? ?? 0,
        questions: decodeList(
          json['questions'] as List<dynamic>? ?? [],
          decodeQuizQuestion,
        ),
      );

  /// Matches `POST /training/quizzes/attempts/:attemptId/submit`'s response
  /// exactly. `score`/`passed` are null while `pendingReview` is true.
  static QuizSubmitResult decodeQuizSubmitResult(Map<String, dynamic> json) => QuizSubmitResult(
        attemptId: json['attemptId'] as String? ?? '',
        state: decodeQuizState(json['state'] as String?),
        pendingReview: json['pendingReview'] as bool? ?? false,
        score: json['score'] as int?,
        maxScore: json['maxScore'] as int? ?? 0,
        passMarks: json['passMarks'] as int? ?? 0,
        passed: json['passed'] as bool?,
      );

  static QuizResultQuestion decodeQuizResultQuestion(Map<String, dynamic> json) => QuizResultQuestion(
        questionId: json['questionId'] as String? ?? '',
        questionText: json['questionText'] as String? ?? '',
        type: decodeQuestionType(json['type'] as String?),
        options: (json['options'] as List<dynamic>?)?.cast<String>(),
        points: json['points'] as int? ?? 0,
        yourSelectedOption: json['yourSelectedOption'] as int?,
        yourAnswerText: json['yourAnswerText'] as String?,
        correct: json['correct'] as bool? ?? false,
        pointsAwarded: json['pointsAwarded'] as int? ?? 0,
      );

  /// Matches `GET /training/quizzes/attempts/:attemptId/result` exactly. An
  /// attempt still `UNDER_REVIEW` comes back with an empty `questions` list
  /// and null `score`/`passed`.
  static QuizResultDetail decodeQuizResultDetail(Map<String, dynamic> json) => QuizResultDetail(
        attemptId: json['attemptId'] as String? ?? '',
        title: json['title'] as String? ?? '',
        state: decodeQuizState(json['state'] as String?),
        score: json['score'] as int?,
        maxScore: json['maxScore'] as int? ?? 0,
        passMarks: json['passMarks'] as int? ?? 0,
        passed: json['passed'] as bool?,
        gradedAt: json['gradedAt'] as String?,
        questions: decodeList(
          json['questions'] as List<dynamic>? ?? [],
          decodeQuizResultQuestion,
        ),
      );

  static List<Map<String, dynamic>> encodeList<T>(
    List<T> items,
    Map<String, dynamic> Function(T) encoder,
  ) => items.map(encoder).toList();

  static List<T> decodeList<T>(
    List<dynamic> json,
    T Function(Map<String, dynamic>) decoder,
  ) => json.map((e) => decoder(e as Map<String, dynamic>)).toList();

  // ── Video certification ── (GET /video-cert/prompts/:series returns
  // `{ count, minDuration, prompts: string[] }` — prompts have no server-side
  // id/title, just the raw question text, so the app derives a stable
  // `prompt_<n>` key (1-based, matching the `promptKey` example in the
  // backend's own API docs) from list position.
  static List<VideoCertPrompt> decodeVideoCertPrompts(Map<String, dynamic> json) {
    final prompts = (json['prompts'] as List<dynamic>? ?? []).cast<String>();
    return [
      for (var i = 0; i < prompts.length; i++)
        VideoCertPrompt(
          id: 'prompt_${i + 1}',
          title: 'Prompt ${i + 1}',
          instructions: prompts[i],
          status: VideoCertStatus.pending,
        ),
    ];
  }

  // ── Video certification upload record ── (matches a row returned by
  // GET /video-cert/list/:staffId exactly — Prisma's VideoCertification
  // model serialized as-is: camelCase field names).
  static VideoCertUploadRecord decodeVideoCertUpload(Map<String, dynamic> json) =>
      VideoCertUploadRecord(
        id: json['id'] as String? ?? '',
        promptKey: json['promptKey'] as String? ?? '',
        reviewStatus: json['reviewStatus'] as String? ?? 'PENDING',
        attemptNumber: json['attemptNumber'] as int? ?? 1,
        reviewNote: (json['reviewNotes'] as String?)?.trim().isEmpty ?? true ? null : (json['reviewNotes'] as String).trim(),
      );

  static const _monthNames = [
    '', 'January', 'February', 'March', 'April', 'May', 'June',
    'July', 'August', 'September', 'October', 'November', 'December',
  ];

  static String _periodLabel(int? month, int? year) {
    if (month == null || year == null || month < 1 || month > 12) return '';
    return '${_monthNames[month]} $year';
  }

  static List<SalaryHouse> _decodeHouses(List<dynamic>? json) => (json ?? [])
      .map((e) => e as Map<String, dynamic>)
      .map((h) => SalaryHouse(
            clientName: h['client_name'] as String? ?? h['clientName'] as String? ?? '',
            placementType: h['placement_type'] as String? ?? h['placementType'] as String? ?? '',
            worked: h['worked'] as String? ?? '',
            grossSalary: (h['gross_salary'] as num?)?.toDouble() ??
                (h['grossSalary'] as num?)?.toDouble() ?? 0,
          ))
      .toList();

  /// `awaiting_approval: [{period_month, period_year}]` — months Finance is
  /// still checking (both GET /staff/salary and GET /staff/payslips).
  static List<SalaryPeriod> _decodeAwaitingApproval(List<dynamic>? json) => [
        for (final e in json ?? const [])
          if (e is Map<String, dynamic> && e['period_month'] is int && e['period_year'] is int)
            SalaryPeriod(
              e['period_month'] as int,
              e['period_year'] as int,
              incentive: _money(e['incentive']),
              advanceRecovery: _money(e['advance_recovery'] ?? e['advanceRecovery']),
            ),
      ];

  /// A money field: a number, or a number sent as a string.
  static double _money(Object? v) =>
      v is num ? v.toDouble() : double.tryParse('${v ?? ''}') ?? 0;

  /// Decodes one `salary`-shaped object — shared by GET /staff/salary's
  /// `salary` field and each row of GET /staff/payslips. /staff/salary is
  /// snake_case (period_month, period_year, pending_houses, days_worked,
  /// gross_salary, esic_employee, pf_employee, total_deductions, arrears,
  /// arrears_note, incentive, incentive_note, advance_recovery,
  /// advance_recovery_note, net_salary, status, houses[]). The API notes
  /// disagree on whether /staff/payslips is camelCase, so both are read.
  /// total_deductions does not include advance_recovery; net_salary already
  /// includes arrears, incentive and advance_recovery, so it is never worked
  /// out here.
  static ({
    String month,
    String ref,
    String gross,
    String deductions,
    String net,
    String status,
    List<SalaryHouse> houses,
    int? presentDays,
    Map<String, double> deductionBreakdown,
    double arrears,
    String? arrearsNote,
    double incentive,
    String? incentiveNote,
    double incentiveEsic,
    double advanceRecovery,
    String? advanceRecoveryNote,
    int pendingHouses,
    double overtimeHours,
    double overtimeAmount,
  }) _decodeSalaryObject(Map<String, dynamic> json) {
    final month = json['period_month'] as int? ?? json['periodMonth'] as int?;
    final year = json['period_year'] as int? ?? json['periodYear'] as int?;
    final esic = (json['esic_employee'] ?? json['esicEmployee']) as num?;
    final pf = (json['pf_employee'] ?? json['pfEmployee']) as num?;
    return (
      month: _periodLabel(month, year),
      ref: '${month ?? ''}-${year ?? ''}',
      gross: CurrencyFormatter.inr(_money(json['gross_salary'] ?? json['grossSalary'])),
      deductions: CurrencyFormatter.inr(_money(json['total_deductions'] ?? json['totalDeductions'])),
      net: CurrencyFormatter.inr(_money(json['net_salary'] ?? json['netSalary'])),
      status: json['status'] as String? ?? '',
      houses: _decodeHouses(json['houses'] as List<dynamic>?),
      presentDays: (json['days_worked'] ?? json['daysWorked']) as int?,
      deductionBreakdown: {
        if (esic != null) 'esic': esic.toDouble(),
        if (pf != null) 'pf': pf.toDouble(),
      },
      arrears: _money(json['arrears']),
      arrearsNote: (json['arrears_note'] ?? json['arrearsNote']) as String?,
      incentive: _money(json['incentive']),
      incentiveNote: (json['incentive_note'] ?? json['incentiveNote']) as String?,
      incentiveEsic: _money(json['incentive_esic'] ?? json['incentiveEsic']),
      advanceRecovery: _money(json['advance_recovery'] ?? json['advanceRecovery']),
      advanceRecoveryNote: (json['advance_recovery_note'] ?? json['advanceRecoveryNote']) as String?,
      pendingHouses: ((json['pending_houses'] ?? json['pendingHouses']) as num?)?.toInt() ?? 0,
      // Overtime (QA WP3.5): already inside gross, shown on its own line.
      overtimeHours: _money(json['overtime_hours'] ?? json['overtimeHours']),
      overtimeAmount: _money(json['overtime_amount'] ?? json['overtimeAmount']),
    );
  }

  // ── Advances ── (GET /me/advances — `{items, balance, can_request,
  // max_amount}`)
  static StaffAdvances decodeAdvances(Map<String, dynamic> json) => StaffAdvances(
        items: decodeList(json['items'] as List<dynamic>? ?? [], decodeAdvance),
        balance: _money(json['balance']),
        canRequest: json['can_request'] as bool? ?? false,
        maxAmount: _money(json['max_amount']),
      );

  static StaffAdvance decodeAdvance(Map<String, dynamic> json) => StaffAdvance(
        id: '${json['id'] ?? ''}',
        amount: _money(json['amount']),
        status: json['status'] as String? ?? '',
        reason: json['reason'] as String?,
        instalments: (json['instalments'] as num?)?.toInt() ?? 1,
        capExempt: json['cap_exempt'] as bool? ?? false,
        recovered: _money(json['recovered']),
        leftToRecover: _money(json['left_to_recover']),
        writtenOff: _money(json['written_off']),
        paidAt: json['paid_at'] as String?,
        payoutMode: json['payout_mode'] as String?,
        payoutRef: json['payout_ref'] as String?,
        closeReason: json['close_reason'] as String?,
        createdAt: json['created_at'] as String?,
      );

  // ── Partial slip ── (GET /me/partial-slip)
  static PartialSlip decodePartialSlip(Map<String, dynamic> json) {
    final staff = json['staff'] as Map<String, dynamic>? ?? const {};
    return PartialSlip(
      staffName: staff['name'] as String? ?? '',
      staffCode: staff['code'] as String? ?? '',
      designation: staff['designation'] as String? ?? '',
      from: json['from'] as String? ?? '',
      to: json['to'] as String? ?? '',
      periodLabel: json['period_label'] as String? ?? '',
      lines: decodeList(json['lines'] as List<dynamic>? ?? [], _decodePartialSlipLine),
      grossSalary: _money(json['gross_salary']),
      esicEmployee: _money(json['esic_employee']),
      pfEmployee: _money(json['pf_employee']),
      netSalary: _money(json['net_salary']),
      alreadyPaidEarly: _money(json['already_paid_early']),
      advanceBalance: _money(json['advance_balance']),
    );
  }

  static PartialSlipLine _decodePartialSlipLine(Map<String, dynamic> json) => PartialSlipLine(
        clientName: json['client_name'] as String? ?? '',
        worked: json['worked'] as String? ?? '',
        gross: _money(json['gross']),
        esic: _money(json['esic']),
        pf: _money(json['pf']),
        net: _money(json['net']),
      );

  // ── Salary summary ── (matches GET /staff/salary exactly — `{"salary":
  // {...}, "awaiting_approval": [...]}` normally, or `{"salary": null,
  // "awaiting_approval": [...], "message": "..."}` as a normal 200 when
  // nothing is approved for the month yet)
  static SalarySummary decodeSalarySummary(Map<String, dynamic> json) {
    final salary = json['salary'] as Map<String, dynamic>?;
    final awaiting = _decodeAwaitingApproval(json['awaiting_approval'] as List<dynamic>?);
    // Final settlements of ended placements (QA WP3.6).
    final settlements = [
      for (final e in json['final_settlements'] as List<dynamic>? ?? const [])
        if (e is Map<String, dynamic>)
          FinalSettlement(
            clientName: e['client_name'] as String? ?? 'Client',
            exitDate: e['exit_date'] as String? ?? '',
            status: e['status'] as String? ?? '',
            amount: _money(e['amount']),
            lines: [
              for (final l in e['lines'] as List<dynamic>? ?? const [])
                if (l is Map<String, dynamic>) (label: l['label'] as String? ?? '', amount: _money(l['amount'])),
            ],
          ),
    ];
    if (salary == null) {
      return SalarySummary(
        hasPayslips: false,
        month: '',
        gross: '',
        deductions: '',
        net: '',
        status: '',
        emptyMessage: json['message'] as String? ?? 'No payroll has been run for you yet.',
        awaitingApproval: awaiting,
        finalSettlements: settlements,
      );
    }
    final s = _decodeSalaryObject(salary);
    return SalarySummary(
      hasPayslips: true,
      month: s.month,
      gross: s.gross,
      deductions: s.deductions,
      net: s.net,
      status: s.status,
      houses: s.houses,
      ref: s.ref,
      arrears: s.arrears,
      arrearsNote: s.arrearsNote,
      incentive: s.incentive,
      incentiveNote: s.incentiveNote,
      advanceRecovery: s.advanceRecovery,
      advanceRecoveryNote: s.advanceRecoveryNote,
      pendingHouses: s.pendingHouses,
      overtimeHours: s.overtimeHours,
      overtimeAmount: s.overtimeAmount,
      awaitingApproval: awaiting,
      finalSettlements: settlements,
    );
  }

  // ── Payslip history ── (GET /staff/payslips — `{"payslips": [...],
  // "total": n, "awaiting_approval": [...]}`; older servers sent the rows
  // as `items`)
  static PayslipHistory decodePayslipHistory(Map<String, dynamic> json) => PayslipHistory(
        payslips: decodeList(
          (json['payslips'] ?? json['items']) as List<dynamic>? ?? [],
          decodePayslip,
        ),
        awaitingApproval: _decodeAwaitingApproval(json['awaiting_approval'] as List<dynamic>?),
      );

  // ── Payslip ── (one row of GET /staff/payslips — same shape as the
  // GET /staff/salary `salary` object)
  static Payslip decodePayslip(Map<String, dynamic> json) {
    final s = _decodeSalaryObject(json);
    return Payslip(
      ref: s.ref,
      month: s.month,
      amount: s.net,
      grossAmount: s.gross,
      deductionsAmount: s.deductions,
      deductionBreakdown: s.deductionBreakdown,
      status: s.status,
      houses: s.houses,
      presentDays: s.presentDays,
      arrears: s.arrears,
      arrearsNote: s.arrearsNote,
      incentive: s.incentive,
      incentiveNote: s.incentiveNote,
      incentiveEsic: s.incentiveEsic,
      advanceRecovery: s.advanceRecovery,
      advanceRecoveryNote: s.advanceRecoveryNote,
      pendingHouses: s.pendingHouses,
    );
  }

  // ── Agreement status ── (GET /staff/agreement — read-only status; the
  // exact field set isn't documented beyond "status", so this decode is
  // tolerant and keeps the existing title/content placeholders when the
  // backend doesn't return document text on this read endpoint)
  /// Server agreement status → app status. PENDING, DRAFT and SENT wait for
  /// a signature; EXPIRED, VOID and REJECTED need a new agreement.
  static AgreementStatus agreementStatus(String? raw) => switch ((raw ?? '').toUpperCase()) {
        'SIGNED' => AgreementStatus.signed,
        'EXPIRED' || 'VOID' || 'REJECTED' => AgreementStatus.expired,
        'PENDING' || 'DRAFT' || 'SENT' => AgreementStatus.pending,
        _ => AgreementStatus.notIssued,
      };

  /// `GET /staff/agreement` → `{agreements: [{id, type, status, signed,
  /// updatedAt}], hasSigned}` (QA R9 / WP1.7: the old decoder read a top-level
  /// `status` the server never sends, so everyone was "not signed").
  static StaffAgreement decodeAgreement(Map<String, dynamic> json) {
    final items = <StaffAgreementItem>[
      for (final a in (json['agreements'] as List<dynamic>? ?? const []).whereType<Map<String, dynamic>>())
        StaffAgreementItem(
          id: a['id'] as String? ?? '',
          type: a['type'] as String? ?? '',
          status: a['signed'] == true ? AgreementStatus.signed : agreementStatus(a['status'] as String?),
          signedAt: (a['signed'] == true || (a['status'] as String?)?.toUpperCase() == 'SIGNED')
              ? (a['signedAt'] as String? ?? a['updatedAt'] as String?)
              : null,
        ),
    ];
    final signed = json['hasSigned'] == true || items.any((i) => i.status == AgreementStatus.signed);
    final AgreementStatus status;
    if (signed) {
      status = AgreementStatus.signed;
    } else if (items.any((i) => i.status == AgreementStatus.pending)) {
      status = AgreementStatus.pending;
    } else if (items.isNotEmpty) {
      status = AgreementStatus.expired;
    } else {
      status = AgreementStatus.notIssued;
    }
    final main = items.where((i) => i.status == status).firstOrNull ?? items.firstOrNull;
    return StaffAgreement(
      id: main?.id ?? '',
      title: main?.title ?? 'Agreement',
      content: '',
      status: status,
      signedAt: main?.signedAt,
      items: items,
    );
  }

  // ── Bank account ── (matches GET /staff/bank-account's `bankAccount`
  // object exactly)
  static BankDetails decodeBankDetails(Map<String, dynamic> json) {
    final b = json['bankAccount'] as Map<String, dynamic>? ?? json;
    return BankDetails(
      accountHolderName: b['accountHolderName'] as String? ?? '',
      accountNumberMasked: b['accountNumberMasked'] as String? ?? '',
      last4: b['last4'] as String? ?? '',
      ifsc: b['ifsc'] as String? ?? '',
      bankName: b['bankName'] as String? ?? '',
      verified: b['verified'] as bool? ?? false,
      verifiedAt: b['verifiedAt'] as String?,
    );
  }
}

/// Server-issued destination for a single video upload — matches
/// POST /video-cert/upload-url's response exactly.
class VideoCertUploadUrlInfo {
  const VideoCertUploadUrlInfo({
    required this.uploadUrl,
    required this.gcsKey,
    this.fields,
  });

  final String uploadUrl;
  final String gcsKey;
  final Map<String, dynamic>? fields;

  factory VideoCertUploadUrlInfo.fromJson(Map<String, dynamic> json) =>
      VideoCertUploadUrlInfo(
        uploadUrl: json['uploadUrl'] as String,
        gcsKey: json['gcsKey'] as String,
        fields: (json['fields'] as Map<String, dynamic>?),
      );
}

/// One row from GET /video-cert/list/:staffId — the staff's own upload
/// history, used to drive per-prompt status badges instead of local state.
class VideoCertUploadRecord {
  const VideoCertUploadRecord({
    required this.id,
    required this.promptKey,
    required this.reviewStatus,
    required this.attemptNumber,
    this.reviewNote,
  });

  final String id;
  final String promptKey;
  final String reviewStatus;
  final int attemptNumber;

  /// The trainer's reason when the video was rejected (WP4.4).
  final String? reviewNote;

  /// An upload row exists, so the video was submitted: anything not yet
  /// approved or rejected (`PENDING`, `IN_REVIEW`, …) is awaiting review —
  /// `uploaded`, never `pending` (which means "not recorded yet").
  VideoCertStatus get status {
    switch (reviewStatus.toUpperCase()) {
      case 'APPROVED':
        return VideoCertStatus.approved;
      case 'REJECTED':
        return VideoCertStatus.rejected;
      default:
        return VideoCertStatus.uploaded;
    }
  }
}

/// Paginated staff documents response DTO.
class StaffDocumentsPageDto {
  const StaffDocumentsPageDto({required this.items, required this.page, required this.total});

  final List<StaffDocument> items;
  final int page;
  final int total;

  factory StaffDocumentsPageDto.fromJson(Map<String, dynamic> json) {
    // The server sends the list as `documents`; `items` kept for safety.
    final items = (json['documents'] as List<dynamic>? ?? json['items'] as List<dynamic>? ?? [])
        .map((e) => StaffDtoCodec.decodeDocument(e as Map<String, dynamic>))
        .toList();
    return StaffDocumentsPageDto(
      items: items,
      page: json['page'] as int? ?? 1,
      total: json['total'] as int? ?? items.length,
    );
  }
}
