import 'package:dio/dio.dart';
import 'package:uuid/uuid.dart';
import '../../../../common/domain/models/placement_entity.dart';
import '../../../../common/domain/models/attendance_entity.dart';
import '../../../../common/domain/models/invoice_entity.dart';
import '../../../../common/domain/models/payment_entity.dart';
import '../../../../common/domain/models/complaint_entity.dart';
import '../../../../common/domain/models/replacement_request_entity.dart';
import '../../../../common/domain/models/notification_entity.dart';
import '../../../../common/domain/models/client_entity.dart';

import '../../../../core/constants/api_constants.dart';
import '../../../../core/constants/storage_keys.dart';
import '../../../../core/data/datasources/base_local_datasource.dart';
import '../../../../core/data/datasources/json_asset_loader.dart';
import '../../../../core/network/api_service.dart';
import '../../domain/models/client_models.dart';
import '../../domain/models/client_snapshot.dart';
import '../../domain/models/staff_request_models.dart';
import '../datasources/client_dummy_api.dart';
import '../models/client_dtos.dart';
import '../models/staff_request_dtos.dart';

class ClientRemoteDataSource extends BaseRemoteDataSource {
  ClientRemoteDataSource(super.dio);

  Future<ClientDashboardData> getDashboard() async {
    final json = await getJson(ApiConstants.clientDashboard);
    return ClientDtoCodec.decodeDashboard(json);
  }

  Future<ClientSnapshot> getSnapshot() async =>
      ClientSnapshot.fromJson(await getJson(ApiConstants.clientSnapshot));

  Future<ClientProfile> getProfile() async {
    final json = await getJson(ApiConstants.clientProfile);
    return ClientDtoCodec.decodeProfile(json);
  }

  /// `PATCH /client/profile` — only the fields sent change. City must come
  /// from `GET /meta/cities`. The phone is the login and is never sent.
  Future<ClientProfile> updateProfile(Map<String, dynamic> fields) async {
    final json = await patchJson(ApiConstants.clientProfile, data: fields);
    return ClientDtoCodec.decodeProfile(json);
  }

  Future<List<ClientAssignedStaff>> getAssignedStaff() async {
    final json = await getJson(ApiConstants.clientAssignedStaff);
    return ClientDtoCodec.decodeList(
      json['assignedStaff'] as List<dynamic>? ?? [],
      ClientDtoCodec.decodeAssignedStaff,
    );
  }

  Future<ClientStaffProfile> getStaffProfile(String staffId) async {
    final json = await getJson(ApiConstants.clientStaffProfile(staffId));
    return ClientDtoCodec.decodeStaffProfile(json);
  }

  Future<ClientTodayAttendance> getTodayAttendance() async {
    final json = await getJson(ApiConstants.clientAttendanceToday);
    return ClientDtoCodec.decodeTodayAttendance(json);
  }

  Future<List<ClientAttendanceRecord>> getAttendanceHistory({String? staffId, String? from, String? to}) async {
    final json = await getJson(
      ApiConstants.clientAttendanceHistory,
      queryParameters: {
        if (staffId != null) 'staff_id': staffId,
        if (from != null) 'from': from,
        if (to != null) 'to': to,
      },
    );
    return ClientDtoCodec.decodeList(
      json['history'] as List<dynamic>? ?? [],
      ClientDtoCodec.decodeAttendanceRecord,
    );
  }

  Future<ClientStaffLocation> getStaffLocation(String staffId) async {
    final json = await getJson(ApiConstants.clientStaffLocation(staffId));
    return ClientDtoCodec.decodeStaffLocation(json);
  }

  Future<void> setHomeLocation({required double lat, required double lng}) async {
    await putJson(ApiConstants.clientHomeLocation, data: {'lat': lat, 'lng': lng});
  }

  Future<void> raiseAttendanceIssue({
    required String message,
    String? staffId,
    String? title,
  }) async {
    await postJson(
      ApiConstants.clientAttendanceRaiseIssue,
      data: {
        'message': message,
        if (staffId != null) 'staff_id': staffId,
        // The quick pick (LATE, LEFT_EARLY, ABSENT, WRONG_TIME): the server
        // turns it into a dispute of the day (QA WP2.7).
        if (title != null) 'kind': title,
      },
    );
  }

  Future<List<ClientInvoice>> getInvoices() async {
    final json = await getJson(ApiConstants.clientInvoices);
    return ClientDtoCodec.decodeList(
      json['invoices'] as List<dynamic>? ?? [],
      ClientDtoCodec.decodeInvoice,
    );
  }

  /// Downloads the invoice as a printable/shareable HTML document — the
  /// same renderer Finance uses internally.
  Future<String> downloadInvoice(String invoiceId) =>
      getText(ApiConstants.clientInvoiceDownload(invoiceId));

  /// GET /client/invoices/:invoiceId — must be the invoice's UUID
  /// (`invoiceId`/`invoiceId` field), never the slash-containing invoice
  /// number (`id`/`invoiceNumber`), which 404s when used as a path segment.
  Future<ClientInvoiceDetail> getInvoiceDetail(String invoiceId) async {
    final json = await getJson(ApiConstants.clientInvoiceDetail(invoiceId));
    return ClientDtoCodec.decodeInvoiceDetail(json);
  }

  Future<List<ClientPaymentHistory>> getPaymentHistory() async {
    final json = await getJson(ApiConstants.clientPaymentHistory);
    return ClientDtoCodec.decodeList(
      json['items'] as List<dynamic>? ?? [],
      ClientDtoCodec.decodePaymentHistory,
    );
  }

  /// GET /client/complaints — returns `{ complaints: [...], total }`, not
  /// the `items` envelope used elsewhere in this file.
  Future<List<ClientComplaint>> getComplaints() async {
    final json = await getJson(ApiConstants.clientComplaints);
    return ClientDtoCodec.decodeList(
      json['complaints'] as List<dynamic>? ?? [],
      ClientDtoCodec.decodeComplaint,
    );
  }

  Future<Map<String, dynamic>> raiseComplaint({
    required String subject,
    required String description,
    List<String>? imagePaths,
  }) async {
    final formMap = <String, dynamic>{
      'subject': subject,
      'description': description,
    };
    if (imagePaths != null) {
      for (var i = 0; i < imagePaths.length; i++) {
        formMap['images[$i]'] = await MultipartFile.fromFile(imagePaths[i]);
      }
    }
    return uploadMultipart(ApiConstants.clientComplaints, formData: FormData.fromMap(formMap));
  }

  /// GET /client/replacements — the client's past replacement requests.
  Future<List<ClientReplacementRequest>> getReplacements() async {
    final json = await getJson(ApiConstants.clientReplacements);
    return ClientDtoCodec.decodeList(
      // The server sends `requests` (QA R11 / WP1.9: reading `items` left
      // the family's list always empty).
      json['requests'] as List<dynamic>? ?? json['items'] as List<dynamic>? ?? [],
      ClientDtoCodec.decodeReplacementRequest,
    );
  }

  /// POST /client/replacements. `placement_id` is required once the client
  /// has more than one staff placed — the backend 400s with a message
  /// asking to pick one; that message is surfaced to the user as-is rather
  /// than guessed at client-side.
  Future<ReplacementRequestResult> postReplacement({
    required String reason,
    String? placementId,
    String? preferredDate,
  }) async {
    final json = await postJson(
      ApiConstants.clientReplacements,
      data: {
        'reason': reason,
        if (placementId != null) 'placement_id': placementId,
        if (preferredDate != null) 'preferred_date': preferredDate,
      },
    );
    return ClientDtoCodec.decodeReplacementResult(json);
  }

  Future<List<ClientNotification>> getNotifications() async {
    final json = await getJson(ApiConstants.clientNotifications);
    return ClientDtoCodec.decodeList(
      json['notifications'] as List<dynamic>? ?? json['items'] as List<dynamic>? ?? [],
      ClientDtoCodec.decodeNotification,
    );
  }

  Future<void> markNotificationRead(String id) async {
    await patchJson(ApiConstants.notificationRead(id));
  }

  // ── Staff requests ──

  Future<List<StaffRequest>> getStaffRequests() async {
    final json = await getJson(ApiConstants.clientStaffRequests);
    return [
      for (final e in (json['items'] as List?) ?? const [])
        if (e is Map<String, dynamic>) StaffRequestDtoCodec.decodeRequest(e),
    ];
  }

  Future<StaffRequest> getStaffRequest(String id) async {
    final json = await getJson(ApiConstants.clientStaffRequest(id));
    return StaffRequestDtoCodec.decodeRequest(json);
  }

  Future<StaffRequest> createStaffRequest(Map<String, dynamic> body) async {
    final json = await postJson(ApiConstants.clientStaffRequests, data: body);
    return StaffRequestDtoCodec.decodeRequest(json);
  }

  Future<void> selectStaffForRequest(String id, {required String staffId, String? note}) =>
      postJson(
        ApiConstants.clientStaffRequestSelect(id),
        data: {'staff_id': staffId, if (note != null && note.isNotEmpty) 'note': note},
      );

  Future<void> rejectStaffRequestShortlist(String id, String reason) =>
      postJson(ApiConstants.clientStaffRequestRejectShortlist(id), data: {'reason': reason});

  Future<void> cancelStaffRequest(String id, String reason) =>
      postJson(ApiConstants.clientStaffRequestCancel(id), data: {'reason': reason});
}

class ClientLocalDataSource extends BaseLocalDataSource {
  ClientLocalDataSource(super.hive);

  Future<void> cacheDashboard(ClientDashboardData data) =>
      saveJson(StorageKeys.clientDashboard, ClientDtoCodec.encodeDashboard(data));

  ClientDashboardData? getDashboard() {
    final json = getJson(StorageKeys.clientDashboard);
    return json != null ? ClientDtoCodec.decodeDashboard(json) : null;
  }

  Future<void> cacheSnapshot(ClientSnapshot s) => saveJson(StorageKeys.clientSnapshot, s.json);

  /// Only today's — yesterday's statuses would mislead.
  ClientSnapshot? getSnapshot(String today) {
    final json = getJson(StorageKeys.clientSnapshot);
    if (json == null) return null;
    final s = ClientSnapshot.fromJson(json);
    return s.date == today ? s : null;
  }

  Future<void> cacheProfile(ClientProfile profile) =>
      saveJson(StorageKeys.clientProfile, ClientDtoCodec.encodeProfile(profile));

  ClientProfile? getProfile() {
    final json = getJson(StorageKeys.clientProfile);
    return json != null ? ClientDtoCodec.decodeProfile(json) : null;
  }

  Future<List<ClientPaymentHistory>> getPaymentHistory() async => [];
  Future<ClientReplacementRequest?> getReplacementStatus() async => null;
  Future<void> requestReplacement(String reason) async {}
  Future<List<ClientNotification>> getNotifications() async => [];
  Future<void> markNotificationRead(String id) async {}

  Future<void> cacheAssignedStaff(List<ClientAssignedStaff> staff) =>
      saveJsonList(
        StorageKeys.clientAssignedStaff,
        ClientDtoCodec.encodeList(staff, ClientDtoCodec.encodeAssignedStaff),
      );

  List<ClientAssignedStaff>? getAssignedStaff() {
    final json = getJsonList(StorageKeys.clientAssignedStaff);
    return json != null
        ? ClientDtoCodec.decodeList(json, ClientDtoCodec.decodeAssignedStaff)
        : null;
  }

  Future<void> cacheStaffProfile(String staffId, ClientStaffProfile profile) =>
      saveJson(
        '${StorageKeys.clientStaffProfile}_$staffId',
        ClientDtoCodec.encodeStaffProfile(profile),
      );

  ClientStaffProfile? getStaffProfile(String staffId) {
    final json = getJson('${StorageKeys.clientStaffProfile}_$staffId');
    return json != null ? ClientDtoCodec.decodeStaffProfile(json) : null;
  }

  Future<void> cacheTodayAttendance(ClientTodayAttendance attendance) =>
      saveJson(
        StorageKeys.clientTodayAttendance,
        ClientDtoCodec.encodeTodayAttendance(attendance),
      );

  ClientTodayAttendance? getTodayAttendance() {
    final json = getJson(StorageKeys.clientTodayAttendance);
    return json != null ? ClientDtoCodec.decodeTodayAttendance(json) : null;
  }

  Future<void> cacheAttendanceHistory(List<ClientAttendanceRecord> history) =>
      saveJsonList(
        StorageKeys.clientAttendanceHistory,
        ClientDtoCodec.encodeList(history, ClientDtoCodec.encodeAttendanceRecord),
      );

  Future<List<ClientAttendanceRecord>> getAttendanceHistory() async {
    final json = getJsonList(StorageKeys.clientAttendanceHistory);
    return json != null
        ? ClientDtoCodec.decodeList(json, ClientDtoCodec.decodeAttendanceRecord)
        : [];
  }

  Future<void> raiseAttendanceIssue({
    required String message,
    String? staffId,
    String? title,
  }) async {}

  Future<void> cacheInvoices(List<ClientInvoice> invoices) => saveJsonList(
    StorageKeys.clientInvoices,
    ClientDtoCodec.encodeList(invoices, ClientDtoCodec.encodeInvoice),
  );

  List<ClientInvoice>? getInvoices() {
    final json = getJsonList(StorageKeys.clientInvoices);
    return json != null
        ? ClientDtoCodec.decodeList(json, ClientDtoCodec.decodeInvoice)
        : null;
  }

  Future<void> cacheComplaints(List<ClientComplaint> complaints) => saveJsonList(
    StorageKeys.clientComplaints,
    ClientDtoCodec.encodeList(complaints, ClientDtoCodec.encodeComplaint),
  );

  Future<List<ClientComplaint>> getComplaints() async {
    final json = getJsonList(StorageKeys.clientComplaints);
    return json != null
        ? ClientDtoCodec.decodeList(json, ClientDtoCodec.decodeComplaint)
        : [];
  }
}

class ClientDummyDataSource {
  ClientDummyDataSource({ClientDummyApi? api, JsonAssetLoader? jsonLoader})
      : _api = api ?? ClientDummyApi(),
        _json = jsonLoader ?? JsonAssetLoader();

  final ClientDummyApi _api;
  final JsonAssetLoader _json;

  Future<ClientDashboardData> getDashboard() async {
    try {
      final json = await _json.loadMap('assets/json/client/dashboard.json');
      return ClientDtoCodec.decodeDashboard(json);
    } catch (_) {
      return _api.getDashboard();
    }
  }

  Future<List<ClientAssignedStaff>> getAssignedStaff() => _api.getAssignedStaff();
  Future<ClientStaffProfile> getStaffProfile(String staffId) => _api.getStaffProfile(staffId);
  Future<ClientTodayAttendance> getTodayAttendance() => _api.getTodayAttendance();
  Future<List<ClientAttendanceRecord>> getAttendanceHistory({String? staffId, String? from, String? to}) =>
      _api.getAttendanceHistory(staffId: staffId);
  Future<ClientStaffLocation> getStaffLocation(String staffId) => _api.getStaffLocation(staffId);
  Future<void> setHomeLocation({required double lat, required double lng}) => _api.setHomeLocation();
  Future<void> raiseAttendanceIssue({
    required String message,
    String? staffId,
    String? title,
  }) => _api.raiseAttendanceIssue(message: message, staffId: staffId, title: title);
  Future<List<ClientInvoice>> getInvoices() => _api.getInvoices();
  Future<List<ClientPaymentHistory>> getPaymentHistory() => _api.getPaymentHistory();
  Future<String> downloadInvoice(String invoiceId) => _api.downloadInvoice(invoiceId);
  Future<List<ClientComplaint>> getComplaints() => _api.getComplaints();
  Future<void> raiseComplaint({required String subject, required String description, int imageCount = 0}) =>
      _api.raiseComplaint(subject: subject, description: description, imageCount: imageCount);
  Future<ClientReplacementRequest?> getReplacementStatus() => _api.getReplacementStatus();
  Future<void> requestReplacement(String reason) => _api.requestReplacement(reason);
  Future<List<ClientNotification>> getNotifications() => _api.getNotifications();
  Future<void> markNotificationRead(String id) => _api.markNotificationRead(id);
  Future<void> makeDemoPayment(String invoiceId, double amount, String method) => _api.makeDemoPayment(invoiceId, amount, method);
  Future<ClientProfile> getProfile() => _api.getProfile();
  Future<ClientProfile> updateProfile(Map<String, dynamic> data) async {
    await _api.updateProfile(data.map((k, v) => MapEntry(k, '$v')));
    return _api.getProfile();
  }
}
