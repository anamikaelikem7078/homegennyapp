/// Care task proof: photo proof on tasks, the food chart the staff must
/// acknowledge, the completion score, the family's proof gallery, daily
/// summary and audit trail. Shapes follow the care-proof mobile brief.
library;

Map<String, dynamic> _map(Object? v) => v is Map<String, dynamic> ? v : const {};
List<Map<String, dynamic>> _maps(Object? v) =>
    [for (final e in (v is List ? v : const [])) if (e is Map<String, dynamic>) e];
List<String> _strings(Object? v) => [for (final e in (v is List ? v : const [])) '$e'];
String? _str(Object? v) => v == null || '$v'.trim().isEmpty ? null : '$v';
num? _num(Object? v) => v is num ? v : num.tryParse('${v ?? ''}');
int _int(Object? v) => _num(v)?.toInt() ?? 0;
DateTime? _time(Object? v) => DateTime.tryParse('${v ?? ''}');

// ── Proof on a task ───────────────────────────────────────────────────────

/// Photo tags the server accepts on `POST /care-files`.
abstract final class ProofTag {
  static const medicine = 'MEDICINE';
  static const patient = 'PATIENT';
  static const mealBefore = 'MEAL_BEFORE';
  static const mealAfter = 'MEAL_AFTER';
  static const reading = 'READING';
  static const setup = 'SETUP';
  static const mobility = 'MOBILITY';
  static const night = 'NIGHT';
  static const checkin = 'CHECKIN';

  /// What the camera button says for each tag.
  static String label(String tag) => switch (tag) {
        medicine => 'Medicine photo',
        patient => 'Photo of the patient',
        mealBefore => 'Plate before',
        mealAfter => 'Plate after',
        reading => 'Device screen',
        setup => 'Setup photo',
        mobility => 'Activity photo',
        night => 'Night check photo',
        checkin => 'Check-in photo',
        _ => 'Photo',
      };
}

/// Flags the server puts on a task.
abstract final class CareFlag {
  static const late = 'LATE';
  static const partialProof = 'PARTIAL_PROOF';
  static const gpsMismatch = 'GPS_MISMATCH';
  static const outsideWindow = 'OUTSIDE_WINDOW';
  static const missed = 'MISSED';
  static const noCameraTime = 'NO_CAMERA_TIME';

  static String label(String flag) => switch (flag) {
        noCameraTime => 'No camera time',
        late => 'Late',
        partialProof => 'Photo missing',
        gpsMismatch => 'Location mismatch',
        outsideWindow => 'Outside time',
        missed => 'Missed',
        _ => flag.replaceAll('_', ' ').toLowerCase(),
      };
}

/// `task.proof`: which photos the task needs and which are in.
class CareProof {
  const CareProof({
    this.type,
    this.required = const [],
    this.videoInstead = false,
    this.uploaded = const [],
    this.missing = const [],
  });

  factory CareProof.fromJson(Map<String, dynamic> j) => CareProof(
        type: _str(j['type']),
        required: _strings(j['required']),
        videoInstead: j['video_instead'] == true,
        uploaded: _strings(j['uploaded']),
        missing: _strings(j['missing']),
      );

  final String? type;

  /// One entry per photo needed, by tag. Two MOBILITY = two photos.
  final List<String> required;

  /// One video can replace all the photos (walks, exercise).
  final bool videoInstead;
  final List<String> uploaded;
  final List<String> missing;

  bool get needsPhotos => required.isNotEmpty;

  /// A video tag counts once uploaded where a video may replace photos. The
  /// server lists uploads by tag, so a VIDEO kind shows up under the
  /// required tag (e.g. MOBILITY) or as "VIDEO".
  bool get hasVideo => uploaded.contains('VIDEO');

  /// "Mark Done" is enabled only when nothing is missing (or a video was
  /// uploaded where one may replace the photos).
  bool get complete => missing.isEmpty || (videoInstead && hasVideo);
}

// ── Food chart (staff) ────────────────────────────────────────────────────

class FoodChartItem {
  const FoodChartItem({required this.label, required this.item});
  factory FoodChartItem.fromJson(Map<String, dynamic> j) =>
      FoodChartItem(label: '${j['label'] ?? ''}', item: '${j['item'] ?? ''}');
  final String label;
  final String item;
}

/// `food_chart` in `GET /staff/care/today` and `GET /staff/care/cook/today`.
class FoodChart {
  const FoodChart({
    required this.version,
    this.red = const [],
    this.amber = const [],
    this.allergiesDeclared = false,
    this.noKnownAllergies = false,
    this.texture,
    this.dietType,
    this.medicalDietNotes,
  });

  factory FoodChart.fromJson(Map<String, dynamic> j) => FoodChart(
        version: _int(j['version']),
        red: [for (final m in _maps(j['red'])) FoodChartItem.fromJson(m)],
        amber: [for (final m in _maps(j['amber'])) FoodChartItem.fromJson(m)],
        allergiesDeclared: j['allergies_declared'] == true,
        noKnownAllergies: j['no_known_allergies'] == true,
        texture: _str(j['texture']),
        dietType: _str(j['diet_type']),
        medicalDietNotes: _str(j['medical_diet_notes']),
      );

  static FoodChart? maybe(Object? v) => v is Map<String, dynamic> && v.isNotEmpty ? FoodChart.fromJson(v) : null;

  final int version;

  /// "Never give": allergies, intolerances, food–medicine interactions.
  final List<FoodChartItem> red;

  /// "Avoid / limit".
  final List<FoodChartItem> amber;
  final bool allergiesDeclared;
  final bool noKnownAllergies;
  final String? texture;
  final String? dietType;
  final String? medicalDietNotes;

  /// "Peanuts, Lactose, Grapefruit (with BP medicine)" for a meal card.
  String get redText => red.map((e) => e.item).join(', ');
}

/// `POST /staff/care/allergy-ack` result.
class AllergyAck {
  const AllergyAck({required this.placementId, required this.profileVersion, this.ackDate, this.acknowledged = false, this.foodChart});
  factory AllergyAck.fromJson(Map<String, dynamic> j) => AllergyAck(
        placementId: '${j['placement_id'] ?? ''}',
        profileVersion: _int(j['profile_version']),
        ackDate: _str(j['ack_date']),
        acknowledged: j['acknowledged'] == true,
        foodChart: FoodChart.maybe(j['food_chart']),
      );
  final String placementId;
  final int profileVersion;
  final String? ackDate;
  final bool acknowledged;
  final FoodChart? foodChart;
}

// ── Score ─────────────────────────────────────────────────────────────────

class CareScoreDay {
  const CareScoreDay({
    required this.date,
    this.frozen = false,
    this.scheduled = 0,
    this.closed = 0,
    this.doneWithProof = 0,
    this.missed = 0,
    this.skipped = 0,
    this.excepted = 0,
    this.flagged = 0,
    this.pending = 0,
    this.score,
  });

  factory CareScoreDay.fromJson(Map<String, dynamic> j) => CareScoreDay(
        date: '${j['date'] ?? ''}',
        frozen: j['frozen'] == true,
        scheduled: _int(j['scheduled']),
        closed: _int(j['closed']),
        doneWithProof: _int(j['done_with_proof']),
        missed: _int(j['missed']),
        skipped: _int(j['skipped']),
        excepted: _int(j['excepted']),
        flagged: _int(j['flagged']),
        pending: _int(j['pending']),
        score: _num(j['score'])?.round(),
      );

  final String date;

  /// false = today, still changing.
  final bool frozen;
  final int scheduled;
  final int closed;
  final int doneWithProof;
  final int missed;
  final int skipped;
  final int excepted;
  final int flagged;
  final int pending;

  /// null when nothing is closed yet: show "—".
  final int? score;

  static List<CareScoreDay> list(Object? v) => [for (final m in _maps(v)) CareScoreDay.fromJson(m)];
}

/// Green 80 and above, amber 70–79, red below 70.
enum ScoreBand { good, warn, bad, none }

ScoreBand scoreBand(int? score) => switch (score) {
      null => ScoreBand.none,
      >= 80 => ScoreBand.good,
      >= 70 => ScoreBand.warn,
      _ => ScoreBand.bad,
    };

class StaffScorePlacement {
  const StaffScorePlacement({required this.placementId, required this.clientName, this.average, this.days = const []});
  factory StaffScorePlacement.fromJson(Map<String, dynamic> j) => StaffScorePlacement(
        placementId: '${j['placement_id'] ?? ''}',
        clientName: _str(j['client_name']) ?? 'Family',
        average: _num(j['average'])?.round(),
        days: CareScoreDay.list(j['days']),
      );
  final String placementId;
  final String clientName;
  final int? average;
  final List<CareScoreDay> days;
}

/// `GET /staff/care/score`.
class StaffScore {
  const StaffScore({required this.from, required this.to, this.placements = const []});
  factory StaffScore.fromJson(Map<String, dynamic> j) => StaffScore(
        from: '${j['from'] ?? ''}',
        to: '${j['to'] ?? ''}',
        placements: [for (final m in _maps(j['placements'])) StaffScorePlacement.fromJson(m)],
      );
  final String from;
  final String to;
  final List<StaffScorePlacement> placements;
}

/// `GET /care/placements/:pid/score`.
class PlacementScore {
  const PlacementScore({this.staffId, this.staffName, this.average, this.escalateBelow = 80, this.days = const []});
  factory PlacementScore.fromJson(Map<String, dynamic> j) {
    final staff = _map(j['staff']);
    return PlacementScore(
      staffId: _str(staff['id']),
      staffName: _str(staff['name']),
      average: _num(j['average'])?.round(),
      escalateBelow: _num(j['escalate_below'])?.toInt() ?? 80,
      days: CareScoreDay.list(j['days']),
    );
  }
  final String? staffId;
  final String? staffName;
  final int? average;
  final int escalateBelow;
  final List<CareScoreDay> days;
}

// ── Gallery (client) ──────────────────────────────────────────────────────

class GalleryTask {
  const GalleryTask({
    required this.id,
    required this.title,
    required this.type,
    required this.time,
    required this.status,
    this.flags = const [],
    this.reviewStatus = 'NONE',
  });
  factory GalleryTask.fromJson(Map<String, dynamic> j) => GalleryTask(
        id: '${j['id'] ?? ''}',
        title: '${j['title'] ?? ''}',
        type: '${j['type'] ?? ''}',
        time: '${j['time'] ?? ''}',
        status: '${j['status'] ?? ''}',
        flags: _strings(j['flags']),
        reviewStatus: _str(j['review_status']) ?? 'NONE',
      );
  final String id;
  final String title;
  final String type;
  final String time;
  final String status;
  final List<String> flags;
  final String reviewStatus;
}

class GalleryFile {
  const GalleryFile({
    required this.id,
    required this.kind,
    this.url,
    this.tag,
    this.capturedAt,
    this.receivedAt,
    this.distanceM,
    this.gps = false,
    this.gpsMismatch = false,
  });
  factory GalleryFile.fromJson(Map<String, dynamic> j) => GalleryFile(
        id: '${j['id'] ?? ''}',
        kind: '${j['kind'] ?? 'PHOTO'}',
        url: _str(j['url']),
        tag: _str(j['tag']),
        capturedAt: _time(j['captured_at']),
        receivedAt: _time(j['received_at']),
        distanceM: _num(j['distance_m'])?.round(),
        gps: j['gps'] == true,
        gpsMismatch: j['gps_mismatch'] == true,
      );
  final String id;
  final String kind;
  final String? url;
  final String? tag;
  final DateTime? capturedAt;
  final DateTime? receivedAt;
  final int? distanceM;
  final bool gps;
  final bool gpsMismatch;

  bool get isVideo => kind == 'VIDEO';
}

class GalleryGroup {
  const GalleryGroup({required this.task, this.files = const []});
  factory GalleryGroup.fromJson(Map<String, dynamic> j) => GalleryGroup(
        task: GalleryTask.fromJson(_map(j['task'])),
        files: [for (final m in _maps(j['files'])) GalleryFile.fromJson(m)],
      );
  final GalleryTask task;
  final List<GalleryFile> files;
}

class GalleryDay {
  const GalleryDay({required this.date, this.groups = const []});
  factory GalleryDay.fromJson(Map<String, dynamic> j) => GalleryDay(
        date: '${j['date'] ?? ''}',
        groups: [for (final m in _maps(j['groups'])) GalleryGroup.fromJson(m)],
      );
  final String date;
  final List<GalleryGroup> groups;
}

/// `GET /care/placements/:pid/gallery`.
class CareGallery {
  const CareGallery({required this.from, required this.to, this.limitedFrom, this.total = 0, this.days = const []});
  factory CareGallery.fromJson(Map<String, dynamic> j) => CareGallery(
        from: '${j['from'] ?? ''}',
        to: '${j['to'] ?? ''}',
        limitedFrom: _str(j['limited_from']),
        total: _int(j['total']),
        days: [for (final m in _maps(j['days'])) GalleryDay.fromJson(m)],
      );
  final String from;
  final String to;

  /// Set when the range was cut to the last 90 days.
  final String? limitedFrom;
  final int total;
  final List<GalleryDay> days;
}

// ── Daily summary (client) ────────────────────────────────────────────────

class SummaryTask {
  const SummaryTask({required this.id, required this.time, required this.title, this.flags = const []});
  factory SummaryTask.fromJson(Map<String, dynamic> j) => SummaryTask(
        id: '${j['id'] ?? ''}',
        time: '${j['time'] ?? ''}',
        title: '${j['title'] ?? ''}',
        flags: _strings(j['flags']),
      );
  final String id;
  final String time;
  final String title;
  final List<String> flags;
}

/// `GET /care/placements/:pid/summary`.
class CareDailySummary {
  const CareDailySummary({
    required this.date,
    this.total = 0,
    this.done = 0,
    this.missed = 0,
    this.skipped = 0,
    this.pending = 0,
    this.withProof = 0,
    this.flagged = 0,
    this.score,
    this.missedTasks = const [],
    this.flaggedTasks = const [],
  });

  factory CareDailySummary.fromJson(Map<String, dynamic> j) => CareDailySummary(
        date: '${j['date'] ?? ''}',
        total: _int(j['total']),
        done: _int(j['done']),
        missed: _int(j['missed']),
        skipped: _int(j['skipped']),
        pending: _int(j['pending']),
        withProof: _int(j['with_proof']),
        flagged: _int(j['flagged']),
        score: _num(j['score'])?.round(),
        missedTasks: [for (final m in _maps(j['missed_tasks'])) SummaryTask.fromJson(m)],
        flaggedTasks: [for (final m in _maps(j['flagged_tasks'])) SummaryTask.fromJson(m)],
      );

  final String date;
  final int total;
  final int done;
  final int missed;
  final int skipped;
  final int pending;
  final int withProof;
  final int flagged;
  final int? score;
  final List<SummaryTask> missedTasks;
  final List<SummaryTask> flaggedTasks;

  /// "Today: 3 of 16 done · 1 with photo proof · 0 missed".
  String headline(String dayLabel) => '$dayLabel: $done of $total done · $withProof with photo proof · $missed missed';
}

// ── Audit trail (client) ──────────────────────────────────────────────────

class AuditItem {
  const AuditItem({
    required this.at,
    required this.event,
    this.taskTitle,
    this.taskTime,
    this.taskDate,
    this.taskType,
    this.taskRemoved = false,
    this.actorRole,
    this.actorName,
    this.payload = const {},
  });

  factory AuditItem.fromJson(Map<String, dynamic> j) {
    final task = _map(j['task']);
    final actor = _map(j['actor']);
    return AuditItem(
      at: _time(j['at']),
      event: '${j['event'] ?? ''}',
      taskTitle: _str(task['title']),
      taskTime: _str(task['time']),
      taskDate: _str(task['date']),
      taskType: _str(task['type']),
      taskRemoved: task['removed'] == true,
      actorRole: _str(actor['role']),
      actorName: _str(actor['name']),
      payload: _map(j['payload']),
    );
  }

  final DateTime? at;

  /// CREATED, REMINDED, ACKED, DONE, SKIPPED, MISSED, FLAGGED, REVIEWED,
  /// ESCALATED, REMOVED.
  final String event;
  final String? taskTitle;
  final String? taskTime;
  final String? taskDate;
  final String? taskType;
  final bool taskRemoved;
  final String? actorRole;
  final String? actorName;
  final Map<String, dynamic> payload;

  /// SYSTEM = HomeGenny (automatic).
  String get actorText => actorRole == 'SYSTEM' ? 'HomeGenny' : (actorName ?? actorRole ?? '');

  /// The free text worth showing after the dash: a reason, a note.
  String? get detail {
    for (final k in const ['reason', 'note', 'notes', 'decision', 'not_consumed_reason']) {
      final v = _str(payload[k]);
      if (v != null) return v;
    }
    final flags = _strings(payload['flags']);
    return flags.isEmpty ? null : flags.map(CareFlag.label).join(', ');
  }
}

/// `GET /care/placements/:pid/audit`.
class CareAuditTrail {
  const CareAuditTrail({this.items = const []});
  factory CareAuditTrail.fromJson(Map<String, dynamic> j) =>
      CareAuditTrail(items: [for (final m in _maps(j['items'])) AuditItem.fromJson(m)]);
  final List<AuditItem> items;
}

// ── Device token ──────────────────────────────────────────────────────────

class DeviceTokenResult {
  const DeviceTokenResult({this.id, this.platform, this.pushEnabled = false});
  factory DeviceTokenResult.fromJson(Map<String, dynamic> j) =>
      DeviceTokenResult(id: _str(j['id']), platform: _str(j['platform']), pushEnabled: j['push_enabled'] == true);
  final String? id;
  final String? platform;

  /// false: the server has no Firebase key yet; push starts when it is added.
  final bool pushEnabled;
}
