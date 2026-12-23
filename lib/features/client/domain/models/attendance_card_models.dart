/// Weekly (Mon–Sun) and monthly attendance approval cards
/// (`GET /client/attendance/cards`). Approving a week confirms those days
/// for billing; approving a month sends that staff member's month to
/// invoicing — no invoice is made until the month is approved.
library;

num? _num(Object? v) => v is num ? v : num.tryParse('${v ?? ''}');
int _int(Object? v) => _num(v)?.toInt() ?? 0;
String? _str(Object? v) => v == null || '$v'.isEmpty ? null : '$v';
bool _bool(Object? v) => v == true || v == 'true';
Map<String, dynamic> _map(Object? v) => v is Map ? Map<String, dynamic>.from(v) : const {};
List<Map<String, dynamic>> _maps(Object? v) => [
      for (final e in (v as List?) ?? const [])
        if (e is Map) Map<String, dynamic>.from(e),
    ];

/// `period` query value / `period.type`.
enum CardPeriodType {
  week('week', 'WEEK'),
  month('month', 'MONTH');

  const CardPeriodType(this.query, this.wire);
  final String query;
  final String wire;

  static CardPeriodType from(Object? raw) =>
      '${raw ?? ''}'.toUpperCase() == 'MONTH' ? CardPeriodType.month : CardPeriodType.week;
}

/// Dot colour of a day (`color`).
abstract final class CardDayColor {
  static const green = 'GREEN'; // present
  static const amber = 'AMBER'; // half day
  static const red = 'RED'; // absent
  static const blue = 'BLUE'; // leave
  static const grey = 'GREY'; // not marked or week off
  static const purple = 'PURPLE'; // disputed, under RM review
}

/// `approval.status`.
abstract final class CardApprovalStatus {
  static const pending = 'PENDING';
  static const approved = 'APPROVED';
  static const notDue = 'NOT_DUE';
  static const blocked = 'BLOCKED';
}

class CardPeriod {
  const CardPeriod({required this.type, required this.from, required this.to, required this.label, required this.ended});

  factory CardPeriod.fromJson(Map<String, dynamic> j) => CardPeriod(
        type: CardPeriodType.from(j['type']),
        from: '${j['from'] ?? ''}',
        to: '${j['to'] ?? ''}',
        label: _str(j['label']) ?? '',
        ended: _bool(j['ended']),
      );

  final CardPeriodType type;

  /// YYYY-MM-DD.
  final String from;
  final String to;

  /// "Week · 14–20 Dec" / "November 2026".
  final String label;
  final bool ended;

  /// The value to ask for this period again: `from` for a week, `YYYY-MM`
  /// for a month.
  String get anchor => type == CardPeriodType.month && from.length >= 7 ? from.substring(0, 7) : from;
}

class CardDay {
  const CardDay({
    required this.date,
    required this.dayOfMonth,
    required this.dayName,
    required this.dayAbbr,
    required this.dayShort,
    required this.attendance,
    required this.color,
    this.clientStatus,
    this.attendanceId,
    this.future = false,
  });

  factory CardDay.fromJson(Map<String, dynamic> j) {
    final date = '${j['date'] ?? ''}';
    return CardDay(
      date: date,
      dayOfMonth: j['day_of_month'] == null ? (int.tryParse(date.length >= 10 ? date.substring(8, 10) : '') ?? 0) : _int(j['day_of_month']),
      dayName: _str(j['day_name']) ?? '',
      dayAbbr: _str(j['day_abbr']) ?? '',
      dayShort: _str(j['day_short']) ?? '',
      attendance: _str(j['attendance']) ?? 'NONE',
      clientStatus: _str(j['client_status']),
      color: _str(j['color'])?.toUpperCase() ?? CardDayColor.grey,
      attendanceId: _str(j['attendance_id']),
      future: _bool(j['future']),
    );
  }

  final String date;
  final int dayOfMonth;
  final String dayName; // "Monday"
  final String dayAbbr; // "Mon"
  final String dayShort; // "M"

  /// PRESENT | HALF_DAY | ABSENT | LEAVE | NONE.
  final String attendance;
  final String? clientStatus;

  /// A [CardDayColor].
  final String color;

  /// Null when the day isn't marked.
  final String? attendanceId;
  final bool future;

  bool get isMarked => attendanceId != null;
  bool get isDisputed => color == CardDayColor.purple;

  /// "Present", "Half day"…
  String get attendanceLabel => switch (attendance) {
        'PRESENT' => 'Present',
        'HALF_DAY' => 'Half day',
        'ABSENT' => 'Absent',
        'LEAVE' => 'Leave',
        _ => 'Not marked',
      };
}

class CardStaff {
  const CardStaff({required this.id, required this.firstName, this.series, this.seriesLabel, this.photoUrl});

  factory CardStaff.fromJson(Map<String, dynamic> j) => CardStaff(
        id: '${j['id'] ?? ''}',
        firstName: _str(j['first_name']) ?? _str(j['name']) ?? 'Staff',
        series: _str(j['series']),
        seriesLabel: _str(j['series_label']),
        photoUrl: _str(j['photo_url']),
      );

  final String id;
  final String firstName;
  final String? series;
  final String? seriesLabel;

  /// Relative (`/client/staff/:id/photo`); needs the bearer token.
  final String? photoUrl;
}

class CardSummary {
  const CardSummary({
    this.present = 0,
    this.halfDay = 0,
    this.absent = 0,
    this.leave = 0,
    this.none = 0,
    this.marked = 0,
    this.totalDays = 0,
  });

  factory CardSummary.fromJson(Map<String, dynamic> j) => CardSummary(
        present: _int(j['present']),
        halfDay: _int(j['half_day']),
        absent: _int(j['absent']),
        leave: _int(j['leave']),
        none: _int(j['none']),
        marked: _int(j['marked']),
        totalDays: _int(j['total_days']),
      );

  final int present;
  final int halfDay;
  final int absent;
  final int leave;
  final int none;
  final int marked;
  final int totalDays;
}

class CardApproval {
  const CardApproval({
    required this.status,
    this.canApprove = false,
    this.blockedReason,
    this.changedAfterApproval = false,
    this.approvedAt,
    this.approvedVia,
  });

  factory CardApproval.fromJson(Map<String, dynamic> j) => CardApproval(
        status: _str(j['status'])?.toUpperCase() ?? CardApprovalStatus.notDue,
        canApprove: _bool(j['can_approve']),
        blockedReason: _str(j['blocked_reason']),
        changedAfterApproval: _bool(j['changed_after_approval']),
        approvedAt: _str(j['approved_at']),
        approvedVia: _str(j['approved_via']),
      );

  /// A [CardApprovalStatus].
  final String status;
  final bool canApprove;
  final String? blockedReason;
  final bool changedAfterApproval;
  final String? approvedAt;

  /// `RM_ON_BEHALF` when the RM approved for the client.
  final String? approvedVia;

  bool get isApproved => status == CardApprovalStatus.approved;
  bool get isPending => status == CardApprovalStatus.pending;
  bool get byRm => approvedVia == 'RM_ON_BEHALF';
}

/// One staff member's card for the period.
class AttendanceCard {
  const AttendanceCard({
    required this.placementId,
    required this.staff,
    required this.days,
    required this.summary,
    required this.approval,
  });

  factory AttendanceCard.fromJson(Map<String, dynamic> j) => AttendanceCard(
        placementId: '${j['placement_id'] ?? ''}',
        staff: CardStaff.fromJson(_map(j['staff'])),
        days: _maps(j['days']).map(CardDay.fromJson).toList(),
        summary: CardSummary.fromJson(_map(j['summary'])),
        approval: CardApproval.fromJson(_map(j['approval'])),
      );

  final String placementId;
  final CardStaff staff;
  final List<CardDay> days;
  final CardSummary summary;
  final CardApproval approval;

  /// The Approve button is live.
  bool get canApprove => approval.isPending && approval.canApprove;
}

/// `GET /client/attendance/cards`.
class AttendanceCardsPage {
  const AttendanceCardsPage({
    required this.period,
    required this.cards,
    this.previous,
    this.next,
    this.pendingCount = 0,
  });

  factory AttendanceCardsPage.fromJson(Map<String, dynamic> j) => AttendanceCardsPage(
        period: CardPeriod.fromJson(_map(j['period'])),
        previous: _str(j['previous']),
        next: _str(j['next']),
        pendingCount: _int(j['pending_count']),
        cards: _maps(j['cards']).map(AttendanceCard.fromJson).toList(),
      );

  final CardPeriod period;

  /// The `from` (week) / `month` (YYYY-MM) of the period before / after.
  final String? previous;
  final String? next;
  final int pendingCount;
  final List<AttendanceCard> cards;
}

/// One period in `GET /client/attendance/cards/pending`.
class PendingCardPeriod {
  const PendingCardPeriod({required this.period, this.pending = 0, this.blocked = 0});

  factory PendingCardPeriod.fromJson(Map<String, dynamic> j) =>
      PendingCardPeriod(period: CardPeriod.fromJson(j), pending: _int(j['pending']), blocked: _int(j['blocked']));

  final CardPeriod period;
  final int pending;
  final int blocked;
}

/// `GET /client/attendance/cards/pending` — the last 4 weeks and 2 months.
class PendingCardsSummary {
  const PendingCardsSummary({this.total = 0, this.periods = const []});

  factory PendingCardsSummary.fromJson(Map<String, dynamic> j) => PendingCardsSummary(
        total: _int(j['total']),
        periods: _maps(j['periods']).map(PendingCardPeriod.fromJson).toList(),
      );

  final int total;
  final List<PendingCardPeriod> periods;

  /// The first period with something to approve.
  PendingCardPeriod? get firstPending {
    for (final p in periods) {
      if (p.pending > 0) return p;
    }
    return null;
  }
}

/// Which page of cards to load: [anchor] is any day of the week (YYYY-MM-DD)
/// or the month (YYYY-MM); null = the last finished one.
typedef CardsQuery = ({CardPeriodType type, String? anchor});
