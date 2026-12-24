import 'package:dio/dio.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import '../../../../common/domain/models/staff_entity.dart';
import '../../../../common/domain/models/user_model.dart';
import '../../../../core/constants/api_constants.dart';
import '../../../../core/constants/storage_keys.dart';
import '../../../../core/data/datasources/base_local_datasource.dart';
import '../../../../core/data/datasources/json_asset_loader.dart';
import '../../../../core/network/api_service.dart';
import '../../domain/models/staff_models.dart';
import '../datasources/staff_dummy_api.dart';
import '../models/staff_dtos.dart';

/// Remote staff API datasource.
class StaffRemoteDataSource extends BaseRemoteDataSource {
  StaffRemoteDataSource(super.dio);

  Future<StaffDashboardData> getDashboard() async {
    final json = await getJson(ApiConstants.staffDashboard);
    return StaffDtoCodec.decodeDashboard(json);
  }

  Future<List<PipelineStage>> getPipeline() async {
    final json = await getJson(ApiConstants.staffPipeline);
    return StaffDtoCodec.decodeList(
      json['items'] as List<dynamic>? ?? [],
      StaffDtoCodec.decodePipelineStage,
    );
  }

  Future<StaffProfile> getProfile() async {
    final json = await getJson(ApiConstants.staffProfile);
    return StaffDtoCodec.decodeProfile(json);
  }

  /// `PUT /staff/profile` with any subset of the wizard's snake_case fields.
  /// Responds with the same shape as GET.
  Future<StaffProfile> updateProfile(Map<String, dynamic> fields) async {
    final json = await putJson(ApiConstants.staffProfile, data: fields);
    return StaffDtoCodec.decodeProfile(json);
  }

  /// `POST /staff/profile/submit` with the whole form — saves it, checks
  /// everything required, then finishes Stage 1.
  Future<StaffProfileSubmitResult> submitProfile(Map<String, dynamic> fields) async {
    final json = await postJson(ApiConstants.staffProfileSubmit, data: fields);
    return StaffProfileSubmitResult.fromJson(json);
  }

  Future<DeploymentInfo> getDeployment() async {
    final json = await getJson(ApiConstants.staffDeployment);
    return StaffDtoCodec.decodeDeployment(json);
  }

  Future<StaffPlacementsToday> getPlacementsToday() async {
    final json = await getJson(ApiConstants.staffPlacements);
    return StaffDtoCodec.decodePlacementsToday(json);
  }

  /// Check-in with the camera selfie (QA WP2.1): sent as multipart `selfie`
  /// with the GPS point. Without a selfie (tests, the dummy build) it is
  /// plain JSON.
  Future<CheckInResult> checkIn({double? latitude, double? longitude, String? placementId, String? selfiePath, DateTime? recordedAt}) async {
    final fields = <String, dynamic>{
      if (latitude != null) 'latitude': latitude,
      if (longitude != null) 'longitude': longitude,
      if (placementId != null) 'placement_id': placementId,
      if (recordedAt != null) 'recorded_at': recordedAt.toUtc().toIso8601String(),
    };
    final json = selfiePath == null || kIsWeb
        ? await postJson(ApiConstants.staffAttendanceCheckIn, data: fields)
        : await uploadMultipart(
            ApiConstants.staffAttendanceCheckIn,
            formData: FormData.fromMap({
              for (final e in fields.entries) e.key: '${e.value}',
              'selfie': await MultipartFile.fromFile(
                selfiePath,
                filename: 'selfie${_imageExt(selfiePath)}',
                contentType: DioMediaType.parse(_imageMime(selfiePath)),
              ),
            }),
          );
    return StaffDtoCodec.decodeCheckInResult(json);
  }

  static String _imageExt(String path) {
    final p = path.toLowerCase();
    if (p.endsWith('.png')) return '.png';
    if (p.endsWith('.webp')) return '.webp';
    return '.jpg';
  }

  static String _imageMime(String path) => switch (_imageExt(path)) {
        '.png' => 'image/png',
        '.webp' => 'image/webp',
        _ => 'image/jpeg',
      };

  /// Sends queued GPS points (at most 50) while checked in. A 400 here
  /// means the shift is closed — callers clear their queue.
  Future<LocationUploadResult> sendLocationPoints(List<LocationPoint> points) async {
    final json = await postJson(
      ApiConstants.staffAttendanceLocation,
      data: {'points': [for (final p in points) p.toJson()]},
    );
    return StaffDtoCodec.decodeLocationUpload(json);
  }

  Future<CheckInResult> checkOut({double? latitude, double? longitude}) async {
    final json = await postJson(
      ApiConstants.staffAttendanceCheckOut,
      data: {
        if (latitude != null) 'latitude': latitude,
        if (longitude != null) 'longitude': longitude,
      },
    );
    return StaffDtoCodec.decodeCheckInResult(json);
  }

  Future<List<AttendanceRecord>> getAttendanceHistory() async {
    final json = await getJson(ApiConstants.staffAttendanceHistory);
    return StaffDtoCodec.decodeList(
      json['history'] as List<dynamic>? ?? [],
      StaffDtoCodec.decodeAttendance,
    );
  }

  /// GET /staff/salary — no id params (staff identity comes from the auth
  /// token); optional [month]/[year] default to the latest period server-side.
  Future<SalarySummary> getSalarySummary({int? month, int? year}) async {
    final json = await getJson(
      ApiConstants.staffSalary,
      queryParameters: {
        if (month != null) 'month': month,
        if (year != null) 'year': year,
      },
    );
    return StaffDtoCodec.decodeSalarySummary(json);
  }

  Future<PayslipHistory> getPayslipHistory() async {
    final json = await getJson(ApiConstants.staffPayslips);
    return StaffDtoCodec.decodePayslipHistory(json);
  }

  Future<Payslip> getPayslip(String ref) async {
    final all = (await getPayslipHistory()).payslips;
    return all.firstWhere(
      (p) => p.ref == ref,
      orElse: () => throw StateError('No payslip found for ref $ref'),
    );
  }

  /// Downloads a rendered payslip PDF as raw bytes. There is no per-payslip
  /// id on the backend — [ref] is the synthetic "$month-$year" key produced
  /// by [StaffDtoCodec], parsed back into the month/year query params the
  /// endpoint actually expects (same convention as GET /staff/salary).
  Future<List<int>> downloadPayslipPdf(String ref) {
    final parts = ref.split('-');
    final month = parts.isNotEmpty ? int.tryParse(parts[0]) : null;
    final year = parts.length > 1 ? int.tryParse(parts[1]) : null;
    return getBytes(
      ApiConstants.staffPayslipPdf,
      queryParameters: {
        if (month != null) 'month': month,
        if (year != null) 'year': year,
      },
    );
  }

  Future<StaffAdvances> getAdvances() async {
    final json = await getJson(ApiConstants.meAdvances);
    return StaffDtoCodec.decodeAdvances(json);
  }

  /// POST /me/advances. A 400 (over the limit, one already open, no salary
  /// on record) surfaces the server's message via the normal error path.
  Future<void> requestAdvance({
    required double amount,
    required String reason,
    required int instalments,
  }) async {
    await postJson(
      ApiConstants.meAdvances,
      data: {'amount': amount, 'reason': reason, 'instalments': instalments},
    );
  }

  /// GET /me/partial-slip. [from] and [to] are YYYY-MM-DD.
  Future<PartialSlip> getPartialSlip({required String from, required String to}) async {
    final json = await getJson(
      ApiConstants.mePartialSlip,
      queryParameters: {'from': from, 'to': to},
    );
    return StaffDtoCodec.decodePartialSlip(json);
  }

  /// GET /me/partial-slip/print — the A4 slip as HTML.
  Future<String> getPartialSlipHtml({required String from, required String to}) => getText(
        ApiConstants.mePartialSlipPrint,
        queryParameters: {'from': from, 'to': to},
      );

  Future<BankDetails> getBankAccount() async {
    final json = await getJson(ApiConstants.staffBankAccount);
    return StaffDtoCodec.decodeBankDetails(json);
  }

  /// PUT /staff/bank-account. Saving always resets `verified` to false
  /// server-side. A 400 (e.g. bad IFSC format) surfaces its message via the
  /// normal Dio/RepositoryExecutor error path — no client-side IFSC regex.
  Future<BankDetails> updateBankAccount({
    required String accountHolderName,
    required String accountNumber,
    required String ifsc,
    String? bankName,
  }) async {
    final json = await putJson(
      ApiConstants.staffBankAccount,
      data: {
        'account_holder_name': accountHolderName,
        'account_number': accountNumber,
        'ifsc': ifsc,
        if (bankName != null) 'bank_name': bankName,
      },
    );
    return StaffDtoCodec.decodeBankDetails(json);
  }

  /// GET /staff/agreement — read-only status; actual e-signing happens via
  /// POST /agreements/:id/sign (a separate, already-wired module).
  Future<StaffAgreement> getAgreementStatus() async {
    final json = await getJson(ApiConstants.staffAgreement);
    return StaffDtoCodec.decodeAgreement(json);
  }

  /// GET /staff/video-certification — read/progress call only; recording and
  /// uploading a video still goes through the existing /video-cert/* flow.
  Future<Map<String, dynamic>> getVideoCertificationProgress() =>
      getJson(ApiConstants.staffVideoCert);

  Future<List<StaffDocument>> getDocuments({int page = 1}) async {
    final json = await getJson(
      ApiConstants.staffDocuments,
      queryParameters: {'page': page, 'per_page': 20},
    );
    return StaffDocumentsPageDto.fromJson(json).items;
  }

  Future<TrainingHome> getTrainingHome() async {
    final json = await getJson(ApiConstants.trainingMine);
    return StaffDtoCodec.decodeTrainingHome(json);
  }

  /// Starts a new quiz attempt, or resumes the open one. 409 means the quiz
  /// can't be started right now (LOCKED/SCHEDULED/UNDER_REVIEW/PASSED/
  /// FAILED) — the caller shows the server's `message` and refreshes the
  /// training home. This surfaces as a normal [Failure] via
  /// [ExceptionHandler], no special handling needed here.
  Future<QuizAttemptStart> startQuiz(String quizId) async {
    final json = await postJson(ApiConstants.trainingQuizStart(quizId));
    return StaffDtoCodec.decodeQuizAttemptStart(json);
  }

  Future<QuizSubmitResult> submitQuizAttempt(
    String attemptId,
    List<TrainingQuizAnswer> answers,
  ) async {
    final json = await postJson(
      ApiConstants.trainingAttemptSubmit(attemptId),
      data: {'answers': answers.map((a) => a.toJson()).toList()},
    );
    return StaffDtoCodec.decodeQuizSubmitResult(json);
  }

  Future<QuizResultDetail> getQuizResult(String attemptId) async {
    final json = await getJson(ApiConstants.trainingAttemptResult(attemptId));
    return StaffDtoCodec.decodeQuizResultDetail(json);
  }

  /// Downloads a training material's bytes (used for the PDF viewer — a
  /// viewer that can't send headers can't hit [viewUrl] directly). Handles
  /// both shapes a material's `viewUrl` can take: a relative path on our own
  /// API (hit through the authenticated Dio instance, bearer attached
  /// automatically) or, once cloud storage is live, an absolute signed URL
  /// that needs no header (hit with a bare Dio so our bearer token is never
  /// sent to a third party) — same trust-what-the-backend-returned principle
  /// as [uploadVideoCertFile].
  Future<List<int>> downloadMaterialBytes(String viewUrl) async {
    if (viewUrl.startsWith('http://') || viewUrl.startsWith('https://')) {
      final response = await Dio().get<List<int>>(
        viewUrl,
        options: Options(responseType: ResponseType.bytes),
      );
      return response.data ?? [];
    }
    final basePath = Uri.parse(ApiConstants.baseUrl).path;
    var path = viewUrl;
    if (basePath.isNotEmpty && path.startsWith(basePath)) {
      path = path.substring(basePath.length);
    }
    return getBytes(path);
  }

  Future<List<StaffNotification>> getNotifications() async {
    final json = await getJson(ApiConstants.staffNotifications);
    return StaffDtoCodec.decodeList(
      json['notifications'] as List<dynamic>? ?? json['items'] as List<dynamic>? ?? [],
      StaffDtoCodec.decodeNotification,
    );
  }

  Future<void> markNotificationRead(String id) async {
    await patchJson(ApiConstants.notificationRead(id));
  }

  Future<Map<String, dynamic>> uploadDocument({
    required PlatformFile file,
    required String name,
    required String type,
  }) async {
    // On web `file_picker`'s `PlatformFile.path` getter throws the moment
    // it's read — never touch it there, only bytes (see uploadVideoCertFile).
    final filePath = kIsWeb ? null : file.path;
    final multipartFile = filePath != null
        ? await MultipartFile.fromFile(filePath, filename: file.name)
        : MultipartFile.fromBytes(file.bytes!, filename: file.name);
    return uploadMultipart(
      ApiConstants.staffDocuments,
      formData: FormData.fromMap({
        'name': name,
        'type': type,
        'document_type': type,
        'file': multipartFile,
      }),
    );
  }

  Future<List<VideoCertPrompt>> getVideoCertPrompts(String series) async {
    final json = await getJson(ApiConstants.videoCertPrompts(series));
    return StaffDtoCodec.decodeVideoCertPrompts(json);
  }

  Future<List<VideoCertUploadRecord>> getVideoCertList(String staffId) async {
    final json = await getJson(ApiConstants.videoCertList(staffId));
    return StaffDtoCodec.decodeList(
      json['items'] as List<dynamic>? ?? [],
      StaffDtoCodec.decodeVideoCertUpload,
    );
  }

  Future<VideoCertUploadUrlInfo> getVideoCertUploadUrl({
    required String staffId,
    required String series,
    required String filename,
    String? sha256Hash,
  }) async {
    final json = await postJson(
      ApiConstants.videoCertUploadUrl,
      data: {
        'staffId': staffId,
        'series': series,
        'filename': filename,
        if (sha256Hash != null) 'sha256Hash': sha256Hash,
      },
    );
    return VideoCertUploadUrlInfo.fromJson(json);
  }

  /// Uploads the raw video file to `uploadUrl` — either our own backend's
  /// local-disk endpoint (a relative path, e.g. `/api/v1/video-cert/local-upload`,
  /// hit through the authenticated Dio instance with a `key` field added) or
  /// a real GCS signed POST URL (absolute, hit with a bare Dio so our
  /// bearer token is never sent to Google) — trusting whichever shape the
  /// backend actually returned rather than assuming one mode.
  Future<void> uploadVideoCertFile({
    required String uploadUrl,
    required String gcsKey,
    required PlatformFile file,
    Map<String, dynamic>? fields,
    void Function(int sent, int total)? onProgress,
  }) async {
    final isAbsolute = uploadUrl.startsWith('http://') || uploadUrl.startsWith('https://');
    final formMap = <String, dynamic>{...?fields};
    if (!isAbsolute) {
      formMap['key'] = gcsKey;
    }
    // On web `file_picker`'s `PlatformFile.path` getter *throws* the moment
    // it's read (not just returns null) — never touch it there, only bytes.
    final filePath = kIsWeb ? null : file.path;
    formMap['file'] = filePath != null
        ? await MultipartFile.fromFile(filePath, filename: file.name)
        : MultipartFile.fromBytes(file.bytes!, filename: file.name);
    final formData = FormData.fromMap(formMap);

    if (isAbsolute) {
      await Dio().post<dynamic>(uploadUrl, data: formData, onSendProgress: onProgress);
      return;
    }

    final basePath = Uri.parse(ApiConstants.baseUrl).path;
    var uploadPath = uploadUrl;
    if (basePath.isNotEmpty && uploadPath.startsWith(basePath)) {
      uploadPath = uploadPath.substring(basePath.length);
    }
    await uploadMultipart(uploadPath, formData: formData, onProgress: onProgress);
  }

  Future<bool> verifyVideoCertHash({required String key, required String expectedHash}) async {
    final json = await postJson(
      ApiConstants.videoCertVerifyHash,
      data: {'key': key, 'expectedHash': expectedHash},
    );
    return json['valid'] as bool? ?? false;
  }

  Future<void> finalizeVideoCert({
    required String staffId,
    required String promptKey,
    required String gcsKey,
    required String expectedHash,
    int? attemptNumber,
  }) async {
    await postJson(
      ApiConstants.videoCertFinalize,
      data: {
        'staffId': staffId,
        'promptKey': promptKey,
        'gcsKey': gcsKey,
        'expectedHash': expectedHash,
        if (attemptNumber != null) 'attemptNumber': attemptNumber,
      },
    );
  }
}

/// Local staff cache datasource (Hive offline storage).
class StaffLocalDataSource extends BaseLocalDataSource {
  StaffLocalDataSource(super.hive, {this.user});

  final UserModel? user;

  Future<void> cacheDashboard(StaffDashboardData data) =>
      saveJson(StorageKeys.staffDashboard, StaffDtoCodec.encodeDashboard(data));

  StaffDashboardData? getDashboard() {
    // The last API response carries the RM; the Hive entity does not.
    final json = getJson(StorageKeys.staffDashboard);
    if (json != null) return StaffDtoCodec.decodeDashboard(json);
    if (user != null && user!.id != 'staff-demo-1') {
      final entity = hive.staffBox.get(user!.id) as StaffEntity?;
      if (entity != null) {
        return StaffDashboardData(
          staffCode: entity.staffCode,
          fullName: entity.name,
          series: '',
          pipelineStage: entity.pipelineStage,
          completionPct: 0,
          assignedRmName: '',
          assignedRmPhone: '',
          todayTasks: const [],
        );
      }
    }
    return null;
  }

  Future<void> cacheProfile(StaffProfile profile) =>
      saveJson(StorageKeys.staffProfile, StaffDtoCodec.encodeProfile(profile));

  StaffProfile? getProfile() {
    final json = getJson(StorageKeys.staffProfile);
    if (json != null) return StaffDtoCodec.decodeProfile(json);
    if (user != null && user!.id != 'staff-demo-1') {
      final entity = hive.staffBox.get(user!.id) as StaffEntity?;
      if (entity != null) {
        return StaffProfile(
          id: entity.id,
          staffCode: entity.staffCode,
          fullName: entity.name,
          mobile: entity.phone,
          email: entity.email ?? '',
          series: '',
          pipelineStage: entity.pipelineStage,
        );
      }
    }
    return null;
  }

  Future<void> cacheDocuments(List<StaffDocument> docs) => saveJsonList(
        StorageKeys.staffDocuments,
        StaffDtoCodec.encodeList(docs, StaffDtoCodec.encodeDocument),
      );

  List<StaffDocument>? getDocuments() {
    final list = getJsonList(StorageKeys.staffDocuments);
    return list?.map(StaffDtoCodec.decodeDocument).toList();
  }

  // Front/back of two-sided documents by id, remembered at upload because
  // the server's list doesn't say which side a file is.
  static const _documentSidesKey = 'staff_document_sides';

  Map<String, String> getDocumentSides() => {
        for (final e in (getJson(_documentSidesKey) ?? const {}).entries)
          if (e.value is String) e.key: e.value as String,
      };

  Future<void> saveDocumentSide(String id, String side) =>
      saveJson(_documentSidesKey, {...getDocumentSides(), id: side});

  Future<void> cachePipeline(List<PipelineStage> stages) => saveJsonList(
        StorageKeys.staffPipeline,
        StaffDtoCodec.encodeList(stages, StaffDtoCodec.encodePipelineStage),
      );

  List<PipelineStage>? getPipeline() {
    final list = getJsonList(StorageKeys.staffPipeline);
    return list?.map(StaffDtoCodec.decodePipelineStage).toList();
  }

  Future<void> cacheNotifications(List<StaffNotification> items) => saveJsonList(
        StorageKeys.staffNotifications,
        StaffDtoCodec.encodeList(items, StaffDtoCodec.encodeNotification),
      );

  List<StaffNotification>? getNotifications() {
    final list = getJsonList(StorageKeys.staffNotifications);
    return list?.map(StaffDtoCodec.decodeNotification).toList();
  }
  
  // -- Missing Methods for Hive Sync --
  
  Future<void> uploadDocument(String name, String type, PlatformFile file) async {
    // Generate UUID, save to document box
    // To implement fully we'd need access to HiveService or a box.
    // For now, we simulate success since the dummy also simulates it.
  }

  Future<List<VideoCertPrompt>> getVideoCertPrompts() async {
    return [];
  }

  Future<void> uploadVideoCert(String promptId) async {}

  Future<StaffAgreement> getAgreement() async {
    return StaffAgreement(id: 'dummy', title: 'title', content: 'content', status: AgreementStatus.pending, signedAt: DateTime.now().toIso8601String());
  }

  Future<void> signAgreement(String signature) async {}

  Future<void> cacheDeployment(DeploymentInfo info) =>
      saveJson(StorageKeys.staffDeployment, StaffDtoCodec.encodeDeployment(info));

  DeploymentInfo? getDeployment() {
    final json = getJson(StorageKeys.staffDeployment);
    return json != null ? StaffDtoCodec.decodeDeployment(json) : null;
  }

  Future<void> cacheAttendanceHistory(List<AttendanceRecord> history) => saveJsonList(
        StorageKeys.staffAttendanceHistory,
        StaffDtoCodec.encodeList(history, StaffDtoCodec.encodeAttendance),
      );

  Future<List<AttendanceRecord>> getAttendanceHistory() async {
    final list = getJsonList(StorageKeys.staffAttendanceHistory);
    return list?.map(StaffDtoCodec.decodeAttendance).toList() ?? [];
  }

  Future<MonthlyAttendance> getMonthlyAttendance(String month) async {
    return MonthlyAttendance(month: month, present: 0, absent: 0, late: 0, leave: 0);
  }
}

/// Dummy staff datasource — JSON assets + in-memory fallback.
class StaffDummyDataSource {
  StaffDummyDataSource({
    StaffDummyApi? api,
    JsonAssetLoader? jsonLoader,
  })  : _api = api ?? StaffDummyApi(),
        _json = jsonLoader ?? JsonAssetLoader();

  final StaffDummyApi _api;
  final JsonAssetLoader _json;

  Future<StaffDashboardData> getDashboard() async {
    try {
      final json = await _json.loadMap('assets/json/staff/dashboard.json');
      return StaffDtoCodec.decodeDashboard(json);
    } catch (_) {
      return _api.getDashboard();
    }
  }

  Future<List<StaffTask>> getTodaysTasks() => _api.getTodaysTasks();
  Future<List<PipelineStage>> getPipeline() => _api.getPipeline();
  Future<StaffProfile> getProfile() => _api.getProfile();
  Future<StaffProfile> updateProfile(Map<String, dynamic> fields) =>
      _api.updateProfile(fields);
  Future<List<StaffDocument>> getDocuments() => _api.getDocuments();
  Future<StaffDocument> getDocument(String id) => _api.getDocument(id);
  Future<void> uploadDocument(String name, String type, PlatformFile file) => _api.uploadDocument(name, type, file);
  Future<void> reuploadDocument(String id, String name) => _api.reuploadDocument(id, name);
  Future<TrainingHome> getTrainingHome() => _api.getTrainingHome();
  Future<QuizAttemptStart> startQuiz(String quizId) => _api.startQuiz(quizId);
  Future<QuizSubmitResult> submitQuizAttempt(String attemptId, List<TrainingQuizAnswer> answers) =>
      _api.submitQuizAttempt(attemptId, answers);
  Future<QuizResultDetail> getQuizResult(String attemptId) => _api.getQuizResult(attemptId);
  Future<List<int>> downloadMaterialBytes(String viewUrl) => _api.downloadMaterialBytes(viewUrl);
  Future<List<VideoCertPrompt>> getVideoCertPrompts() => _api.getVideoCertPrompts();
  Future<void> uploadVideoCert(String promptId) => _api.uploadVideoCert(promptId);
  Future<StaffAgreement> getAgreement() => _api.getAgreement();
  Future<void> signAgreement(String signature) => _api.signAgreement(signature);
  Future<DeploymentInfo> getDeployment() => _api.getDeployment();
  Future<AttendanceRecord?> getTodayAttendance() => _api.getTodayAttendance();
  Future<StaffPlacementsToday> getPlacementsToday() => _api.getPlacementsToday();
  Future<CheckInResult> checkIn({double? latitude, double? longitude, String? placementId, String? selfiePath, DateTime? recordedAt}) =>
      _api.checkIn(latitude: latitude, longitude: longitude, placementId: placementId);
  Future<LocationUploadResult> sendLocationPoints(List<LocationPoint> points) =>
      _api.sendLocationPoints(points);
  Future<CheckInResult> checkOut({double? latitude, double? longitude}) =>
      _api.checkOut(latitude: latitude, longitude: longitude);
  Future<List<AttendanceRecord>> getAttendanceHistory() => _api.getAttendanceHistory();
  Future<MonthlyAttendance> getMonthlyAttendance(String month) =>
      _api.getMonthlyAttendance(month);
  Future<SalarySummary> getSalarySummary({SalaryPeriod? period}) => _api.getSalarySummary(period: period);
  Future<PayslipHistory> getPayslipHistory() => _api.getPayslipHistory();
  Future<Payslip> getPayslip(String id) => _api.getPayslip(id);
  Future<List<int>> downloadPayslipPdf(String ref) => _api.downloadPayslipPdf(ref);
  Future<StaffAdvances> getAdvances() => _api.getAdvances();
  Future<void> requestAdvance({required double amount, required String reason, required int instalments}) =>
      _api.requestAdvance(amount: amount, reason: reason, instalments: instalments);
  Future<PartialSlip> getPartialSlip({required String from, required String to}) =>
      _api.getPartialSlip(from: from, to: to);
  Future<String> getPartialSlipHtml({required String from, required String to}) =>
      _api.getPartialSlipHtml(from: from, to: to);
  Future<BankDetails> getBankDetails() => _api.getBankDetails();
  Future<List<StaffNotification>> getNotifications() => _api.getNotifications();
  Future<void> markNotificationRead(String id) => _api.markNotificationRead(id);
  Future<void> updatePassword(String current, String newPassword) =>
      _api.updatePassword(current, newPassword);
}
