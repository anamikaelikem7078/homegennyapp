import 'package:file_picker/file_picker.dart';

import '../../../../core/config/app_config.dart';
import '../../../../core/data/repository_executor.dart';
import '../../../../core/exceptions/failures.dart';
import '../../../../core/utils/file_hash.dart';
import '../../../../core/utils/result.dart';
import '../../domain/models/staff_models.dart';
import '../../domain/repositories/staff_repository.dart';
import '../datasources/staff_datasource.dart';

/// Staff repository — remote + local cache + dummy JSON fallback.
class StaffRepositoryImpl implements StaffRepository {
  StaffRepositoryImpl({
    required RepositoryExecutor executor,
    required StaffRemoteDataSource remote,
    required StaffLocalDataSource local,
    required StaffDummyDataSource dummy,
  })  : _executor = executor,
        _remote = remote,
        _local = local,
        _dummy = dummy;

  final RepositoryExecutor _executor;
  final StaffRemoteDataSource _remote;
  final StaffLocalDataSource _local;
  final StaffDummyDataSource _dummy;

  // Remote first — the executor falls back to the local cache only when
  // offline or the call fails, so RM assignment and stage changes show up.
  //
  // No dummy fallback outside dummy mode: offline with no cache must show an
  // error, never a demo name, RM or series.
  @override
  Future<Result<StaffDashboardData>> getDashboard() => _executor.fetch(
        remote: _remote.getDashboard,
        cache: _local.cacheDashboard,
        local: () async => _local.getDashboard(),
        dummy: AppConfig.useDummyApi ? _dummy.getDashboard : null,
      );

  // Note: there is no separate /staff/tasks/today endpoint on the backend —
  // todayTasks is embedded in GET /staff/dashboard, so today's tasks are
  // derived from the dashboard fetch rather than a dedicated remote call.
  @override
  Future<Result<List<StaffTask>>> getTodaysTasks() async {
    final result = await getDashboard();
    return result.fold(
      onSuccess: (d) => Success(d.todayTasks),
      onError: (f) => Error(f),
    );
  }

  @override
  Future<Result<List<PipelineStage>>> getPipeline() => _executor.fetch(
        remote: _remote.getPipeline,
        cache: _local.cachePipeline,
        local: () async => _local.getPipeline(),
        dummy: _dummy.getPipeline,
      );

  @override
  Future<Result<StaffProfile>> getProfile() => _executor.fetch(
        remote: _remote.getProfile,
        cache: _local.cacheProfile,
        local: () async => _local.getProfile(),
        dummy: AppConfig.useDummyApi ? _dummy.getProfile : null,
      );

  @override
  Future<Result<StaffProfile>> updateProfile(Map<String, dynamic> fields) =>
      _executor.mutate(
        remote: () async {
          final profile = await _remote.updateProfile(fields);
          await _local.cacheProfile(profile);
          return profile;
        },
        dummy: () => _dummy.updateProfile(fields),
      );

  @override
  Future<Result<StaffProfileSubmitResult>> submitProfile(Map<String, dynamic> fields) =>
      _executor.mutate(remote: () => _remote.submitProfile(fields));

  @override
  Future<Result<List<StaffDocument>>> getDocuments() => _executor.fetch(
        remote: _remote.getDocuments,
        cache: _local.cacheDocuments,
        local: () async => _local.getDocuments(),
        dummy: _dummy.getDocuments,
      );

  @override
  Future<Result<StaffDocument>> getDocument(String id) async {
    if (AppConfig.useDummyApi) return _executor.fetch(dummy: () => _dummy.getDocument(id));
    // The server has no single-document endpoint: read it from the real list.
    final list = await getDocuments();
    return list.fold(
      onSuccess: (docs) {
        for (final d in docs) {
          if (d.id == id) return Success(d);
        }
        return const Error(ServerFailure(message: 'This document was not found.'));
      },
      onError: (f) => Error(f),
    );
  }

  @override
  Future<Result<void>> uploadDocument(String name, String type, PlatformFile file) =>
      _executor.mutateVoid(
        remote: () async {
          await _remote.uploadDocument(file: file, name: name, type: type);
        },
        dummy: () async {
          await _local.uploadDocument(name, type, file);
          await _dummy.uploadDocument(name, type, file);
        },
      );

  @override
  Future<Result<void>> reuploadDocument(String id, String name) =>
      _executor.mutateVoid(dummy: () => _dummy.reuploadDocument(id, name));

  @override
  Future<Result<TrainingHome>> getTrainingHome() => _executor.fetch(
        remote: _remote.getTrainingHome,
        dummy: _dummy.getTrainingHome,
      );

  @override
  Future<Result<QuizAttemptStart>> startQuiz(String quizId) => _executor.mutate(
        remote: () => _remote.startQuiz(quizId),
        dummy: () => _dummy.startQuiz(quizId),
      );

  @override
  Future<Result<QuizSubmitResult>> submitQuizAttempt(
    String attemptId,
    List<TrainingQuizAnswer> answers,
  ) =>
      _executor.mutate(
        remote: () => _remote.submitQuizAttempt(attemptId, answers),
        dummy: () => _dummy.submitQuizAttempt(attemptId, answers),
      );

  @override
  Future<Result<QuizResultDetail>> getQuizResult(String attemptId) => _executor.fetch(
        remote: () => _remote.getQuizResult(attemptId),
        dummy: () => _dummy.getQuizResult(attemptId),
      );

  @override
  Future<Result<List<int>>> downloadTrainingMaterial(String viewUrl) => _executor.mutate(
        remote: () => _remote.downloadMaterialBytes(viewUrl),
        dummy: () => _dummy.downloadMaterialBytes(viewUrl),
      );

  // The video-cert endpoints key everything on staff_applicants.id (checked
  // via phone-match ownership), which is a different id from the logged-in
  // *user* account — /staff/profile's `id` field is the latter. Only
  // `staffApplicantId` is safe to send here.
  String _requireStaffApplicantId(StaffProfile profile) {
    final id = profile.staffApplicantId;
    if (id == null || id.isEmpty) {
      throw StateError('No staff record linked to this account yet.');
    }
    return id;
  }

  @override
  Future<Result<List<VideoCertPrompt>>> getVideoCertPrompts() => _executor.fetch(
        remote: () async {
          final profile = await _remote.getProfile();
          final staffId = _requireStaffApplicantId(profile);
          final prompts = await _remote.getVideoCertPrompts(profile.series);
          final uploads = await _remote.getVideoCertList(staffId);
          return prompts.map((prompt) {
            final matches = uploads.where((u) => u.promptKey == prompt.id);
            if (matches.isEmpty) return prompt;
            // Most recent attempt for this prompt drives its badge — list is
            // already ordered by createdAt desc, so the first match is latest.
            final latest = matches.first;
            return VideoCertPrompt(
              id: prompt.id,
              title: prompt.title,
              instructions: prompt.instructions,
              status: latest.status,
              reviewNote: latest.reviewNote,
            );
          }).toList();
        },
        local: () async => await _local.getVideoCertPrompts().then((l) => l.isEmpty ? null : l),
        dummy: _dummy.getVideoCertPrompts,
      );

  @override
  Future<Result<void>> uploadVideoCert(
    String promptId,
    PlatformFile file, {
    void Function(int sent, int total)? onProgress,
  }) =>
      _executor.mutateVoid(
        remote: () async {
          if (file.size > kMaxVideoCertBytes) {
            throw ArgumentError('Video is too large. Maximum size is 500 MB.');
          }
          final profile = await _remote.getProfile();
          final staffId = _requireStaffApplicantId(profile);
          final expectedHash = await sha256OfPlatformFile(file);

          final previousUploads = await _remote.getVideoCertList(staffId);
          final attemptNumber = previousUploads
                  .where((u) => u.promptKey == promptId)
                  .length +
              1;

          final destination = await _remote.getVideoCertUploadUrl(
            staffId: staffId,
            series: profile.series,
            filename: file.name,
            sha256Hash: expectedHash,
          );

          await _remote.uploadVideoCertFile(
            uploadUrl: destination.uploadUrl,
            gcsKey: destination.gcsKey,
            file: file,
            fields: destination.fields,
            onProgress: onProgress,
          );

          await _remote.finalizeVideoCert(
            staffId: staffId,
            promptKey: promptId,
            gcsKey: destination.gcsKey,
            expectedHash: expectedHash,
            attemptNumber: attemptNumber,
          );
        },
        dummy: () async {
          await _local.uploadVideoCert(promptId);
          await _dummy.uploadVideoCert(promptId);
        },
      );

  @override
  Future<Result<StaffAgreement>> getAgreement() => _executor.fetch(
        // No phone-side fallback: a made-up "pending" copy hid real errors.
        remote: _remote.getAgreementStatus,
        dummy: _dummy.getAgreement,
      );

  @override
  Future<Result<void>> signAgreement(String signature) =>
      _executor.mutateVoid(dummy: () async { await _local.signAgreement(signature); await _dummy.signAgreement(signature); });

  @override
  Future<Result<DeploymentInfo>> getDeployment() => _executor.fetch(
        remote: _remote.getDeployment,
        cache: _local.cacheDeployment,
        local: () async => _local.getDeployment(),
        dummy: _dummy.getDeployment,
      );

  // Note: there is no separate GET /staff/attendance/today endpoint — "today"
  // is derived from the attendance-history list (the most recent entry
  // matching today's date), matching the backend's actual data model.
  @override
  Future<Result<AttendanceRecord?>> getTodayAttendance() async {
    final result = await getAttendanceHistory();
    return result.fold(
      onSuccess: (history) {
        final today = DateTime.now().toIso8601String().substring(0, 10);
        for (final r in history) {
          if (r.date == today) return Success(r);
        }
        // No record for today yet — a new shift starts fresh, so don't fall
        // back to a previous (already-completed) day's record here or the
        // check-in toggle would stay stuck showing "Shift Completed" forever.
        return const Success(null);
      },
      onError: (f) => Error(f),
    );
  }

  @override
  Future<Result<StaffPlacementsToday>> getPlacementsToday() => _executor.mutate(
        remote: _remote.getPlacementsToday,
        dummy: _dummy.getPlacementsToday,
      );

  @override
  Future<Result<CheckInResult>> checkIn({double? latitude, double? longitude, String? placementId, String? selfiePath, DateTime? recordedAt}) =>
      _executor.mutate(
        remote: () => _remote.checkIn(latitude: latitude, longitude: longitude, placementId: placementId, selfiePath: selfiePath, recordedAt: recordedAt),
        dummy: () => _dummy.checkIn(latitude: latitude, longitude: longitude, placementId: placementId),
      );

  @override
  Future<Result<LocationUploadResult>> sendLocationPoints(List<LocationPoint> points) => _executor.mutate(
        remote: () => _remote.sendLocationPoints(points),
        dummy: () => _dummy.sendLocationPoints(points),
      );

  @override
  Future<Result<CheckInResult>> checkOut({double? latitude, double? longitude}) =>
      _executor.mutate(
        remote: () => _remote.checkOut(latitude: latitude, longitude: longitude),
        dummy: () => _dummy.checkOut(latitude: latitude, longitude: longitude),
      );

  @override
  Future<Result<List<AttendanceRecord>>> getAttendanceHistory() => _executor.fetch(
        remote: _remote.getAttendanceHistory,
        cache: _local.cacheAttendanceHistory,
        local: () async {
          final l = await _local.getAttendanceHistory();
          return l.isEmpty ? null : l;
        },
        dummy: _dummy.getAttendanceHistory,
      );

  @override
  Future<Result<MonthlyAttendance>> getMonthlyAttendance(String month) =>
      _executor.fetch(local: () async => await _local.getMonthlyAttendance(month), dummy: () => _dummy.getMonthlyAttendance(month));

  @override
  Future<Result<SalarySummary>> getSalarySummary({SalaryPeriod? period}) => _executor.fetch(
        remote: () => _remote.getSalarySummary(month: period?.month, year: period?.year),
        dummy: () => _dummy.getSalarySummary(period: period),
      );

  @override
  Future<Result<PayslipHistory>> getPayslipHistory() => _executor.fetch(
        remote: _remote.getPayslipHistory,
        dummy: _dummy.getPayslipHistory,
      );

  @override
  Future<Result<Payslip>> getPayslip(String ref) => _executor.fetch(
        remote: () => _remote.getPayslip(ref),
        dummy: () => _dummy.getPayslip(ref),
      );

  @override
  Future<Result<List<int>>> downloadPayslipPdf(String ref) => _executor.mutate(
        remote: () => _remote.downloadPayslipPdf(ref),
        dummy: () => _dummy.downloadPayslipPdf(ref),
      );

  @override
  Future<Result<StaffAdvances>> getAdvances() => _executor.fetch(
        remote: _remote.getAdvances,
        dummy: _dummy.getAdvances,
      );

  @override
  Future<Result<void>> requestAdvance({required double amount, required String reason, required int instalments}) =>
      _executor.mutateVoid(
        remote: () => _remote.requestAdvance(amount: amount, reason: reason, instalments: instalments),
        dummy: () => _dummy.requestAdvance(amount: amount, reason: reason, instalments: instalments),
      );

  @override
  Future<Result<PartialSlip>> getPartialSlip({required String from, required String to}) => _executor.fetch(
        remote: () => _remote.getPartialSlip(from: from, to: to),
        dummy: () => _dummy.getPartialSlip(from: from, to: to),
      );

  @override
  Future<Result<String>> getPartialSlipHtml({required String from, required String to}) => _executor.fetch(
        remote: () => _remote.getPartialSlipHtml(from: from, to: to),
        dummy: () => _dummy.getPartialSlipHtml(from: from, to: to),
      );

  @override
  Future<Result<BankDetails>> getBankDetails() => _executor.fetch(
        remote: _remote.getBankAccount,
        dummy: _dummy.getBankDetails,
      );

  @override
  Future<Result<BankDetails>> updateBankDetails({
    required String accountHolderName,
    required String accountNumber,
    required String ifsc,
    String? bankName,
  }) =>
      _executor.mutate(
        remote: () => _remote.updateBankAccount(
          accountHolderName: accountHolderName,
          accountNumber: accountNumber,
          ifsc: ifsc,
          bankName: bankName,
        ),
      );

  @override
  Future<Result<List<StaffNotification>>> getNotifications() => _executor.fetch(
        remote: _remote.getNotifications,
        cache: _local.cacheNotifications,
        local: () async => _local.getNotifications(),
        dummy: _dummy.getNotifications,
      );

  @override
  Future<Result<void>> markNotificationRead(String id) =>
      _executor.mutateVoid(remote: () => _remote.markNotificationRead(id), dummy: () => _dummy.markNotificationRead(id));

  @override
  Future<Result<void>> updatePassword(String current, String newPassword) =>
      _executor.mutateVoid(dummy: () => _dummy.updatePassword(current, newPassword));
}
