// Care-proof API samples from the mobile brief (test household), plus a
// tiny JPEG builder with an EXIF block for the capture-time reader.
import 'dart:convert';
import 'dart:typed_data';

Map<String, dynamic> _copy(Map<String, dynamic> m) => jsonDecode(jsonEncode(m)) as Map<String, dynamic>;

Map<String, dynamic> medicineTaskJson() => _copy({
      'id': 'd2f8ebd3-52e0-4306-ad2a-419edb7c1282',
      'date': '2026-12-09',
      'type': 'MEDICATION',
      'title': 'Metformin 500 mg · after food',
      'time': '08:00',
      'status': 'PENDING',
      'window_start': '2026-12-09T02:00:00.000Z',
      'window_end': '2026-12-09T03:00:00.000Z',
      'due_soon': false,
      'acknowledged_at': null,
      'reminder_count': 0,
      'flags': [],
      'review_status': 'NONE',
      'consumption': null,
      'not_consumed_reason': null,
      'proof': {'type': 'MEDICATION', 'required': ['MEDICINE'], 'video_instead': false, 'uploaded': [], 'missing': ['MEDICINE']},
      'target': {'route': 'ORAL', 'food_relation': 'AFTER'},
      'value': null,
      'out_of_range': false,
      'skip_reason': null,
      'notes': null,
      'photo_file_ids': [],
      'done_at': null,
    });

Map<String, dynamic> _foodChart() => {
      'version': 1,
      'red': [
        {'label': 'Allergy', 'item': 'Peanuts'},
        {'label': 'Intolerance', 'item': 'Lactose'},
        {'label': 'With medicine', 'item': 'Grapefruit (with BP medicine)'},
      ],
      'amber': [
        {'label': 'Restricted', 'item': 'Sugar'},
        {'label': 'Restricted', 'item': 'Fried food'},
      ],
      'allergies_declared': true,
      'no_known_allergies': false,
      'texture': 'SOFT',
      'diet_type': 'VEG',
      'medical_diet_notes': 'Diabetic diet, small portions',
    };

/// `GET /staff/care/today` with one of each task type.
Map<String, dynamic> staffTodayJson({bool ackRequired = true}) => _copy({
      'date': '2026-12-09',
      'placements': [
        {
          'placement_id': '327fadf5-0000',
          'client': {'id': 'c1', 'name': 'Proof Test House', 'address': '12 MG Road, Pune'},
          'plan': {'id': 'plan-1', 'version': 1, 'acknowledged': true, 'changes': []},
          'food_chart': _foodChart(),
          'allergy_ack_required': ackRequired,
          'summary': {'total': 6, 'done': 1, 'pending': 4, 'missed': 0, 'skipped': 0},
          'tasks': [
            {
              ...medicineTaskJson(),
              'id': 'checkin',
              'type': 'PATIENT_CHECKIN',
              'title': 'Patient check-in photo',
              'time': '02:42',
              'status': 'DONE',
              'proof': {'type': 'PATIENT_CHECKIN', 'required': ['PATIENT'], 'video_instead': false, 'uploaded': ['PATIENT'], 'missing': []},
            },
            {...medicineTaskJson(), 'due_soon': true, 'reminder_count': 1},
            {
              ...medicineTaskJson(),
              'id': 'meal',
              'type': 'MEAL',
              'title': 'Lunch · Dal, Rice',
              'time': '13:00',
              'proof': {'type': 'MEAL', 'required': ['MEAL_BEFORE', 'MEAL_AFTER'], 'video_instead': false, 'uploaded': [], 'missing': ['MEAL_BEFORE', 'MEAL_AFTER']},
            },
            {
              ...medicineTaskJson(),
              'id': 'walk',
              'type': 'ACTIVITY',
              'title': 'Evening walk with a long title that has to wrap on a small phone',
              'time': '17:30',
              'proof': {'type': 'ACTIVITY', 'required': ['MOBILITY', 'MOBILITY'], 'video_instead': true, 'uploaded': ['MOBILITY'], 'missing': ['MOBILITY']},
            },
            {
              ...medicineTaskJson(),
              'id': 'bp',
              'type': 'VITAL',
              'title': 'Blood pressure',
              'time': '09:00',
              'status': 'MISSED',
              'flags': ['MISSED'],
              'target': {'type': 'BP', 'unit': 'mmHg', 'systolic_min': 90, 'systolic_max': 140, 'diastolic_min': 60, 'diastolic_max': 90},
              'proof': {'type': 'VITAL', 'required': ['READING'], 'video_instead': false, 'uploaded': [], 'missing': ['READING']},
            },
            {
              ...medicineTaskJson(),
              'id': 'night',
              'type': 'NIGHT_CHECK',
              'title': 'Night check',
              'time': '04:00',
              'status': 'DONE',
              'flags': ['PARTIAL_PROOF', 'LATE'],
              'review_status': 'PENDING',
              'proof': {'type': 'NIGHT_CHECK', 'required': ['NIGHT'], 'video_instead': false, 'uploaded': [], 'missing': ['NIGHT']},
            },
          ],
          'report': null,
        },
      ],
    });

Map<String, dynamic> uploadJson() => _copy({
      'id': '59404f40-e919-4238-af9f-d9264b7c901d',
      'kind': 'PHOTO',
      'mime_type': 'image/jpeg',
      'size': 632,
      'url': '/api/v1/care-files/59404f40-e919-4238-af9f-d9264b7c901d',
      'task_id': 'c7f81814-d13b-4b4f-aabe-52ba233b4504',
      'tag': 'PATIENT',
      'captured_at': '2026-12-08T21:12:54.308Z',
      'distance_m': 11,
      'home_known': true,
      'flags_added': [],
      'window': {'start': '2026-12-08T21:12:00.000Z', 'end': '2026-12-08T21:42:00.000Z'},
    });

Map<String, dynamic> staffScoreJson() => _copy({
      'from': '2026-12-03',
      'to': '2026-12-09',
      'placements': [
        {
          'placement_id': '327fadf5-0000',
          'client_name': 'Proof Test House',
          'average': 75,
          'days': [
            {'date': '2026-12-09', 'frozen': false, 'scheduled': 16, 'closed': 4, 'done_with_proof': 3, 'missed': 0, 'skipped': 1, 'excepted': 0, 'flagged': 1, 'pending': 12, 'score': 75},
          ],
        },
      ],
    });

/// Seven days of scores across all three colour bands and an empty day.
List<Map<String, dynamic>> weekScoreDays() => [
      for (final (i, s) in const [(3, 92), (4, 81), (5, 74), (6, null), (7, 55), (8, 100), (9, 75)].indexed)
        {
          'date': '2026-12-0${s.$1}',
          'frozen': i < 6,
          'scheduled': 16,
          'closed': 10,
          'done_with_proof': 8,
          'missed': 1,
          'skipped': 1,
          'excepted': 0,
          'flagged': 1,
          'pending': 0,
          'score': s.$2,
        },
    ];

Map<String, dynamic> galleryJson() => _copy({
      'from': '2026-12-09',
      'to': '2026-12-09',
      'limited_from': null,
      'total': 1,
      'days': [
        {
          'date': '2026-12-09',
          'groups': [
            {
              'task': {'id': 'c7f8', 'title': 'Patient check-in photo', 'type': 'PATIENT_CHECKIN', 'time': '02:42', 'status': 'DONE', 'flags': [], 'review_status': 'NONE'},
              'files': [
                {
                  'id': '5940',
                  'kind': 'PHOTO',
                  'url': '/api/v1/care-files/5940',
                  'tag': 'PATIENT',
                  'captured_at': '2026-12-08T21:12:54.308Z',
                  'received_at': '2026-12-08T21:12:54.340Z',
                  'distance_m': 11,
                  'gps': true,
                  'gps_mismatch': false,
                },
              ],
            },
          ],
        },
      ],
    });

/// A busier gallery day: flags, review states, a video, a mismatch.
Map<String, dynamic> busyGalleryJson() {
  final g = galleryJson();
  final groups = (g['days'] as List).first['groups'] as List;
  groups.add({
    'task': {'id': 'meal', 'title': 'Lunch · Dal, Rice, Mixed vegetable curry', 'type': 'MEAL', 'time': '13:00', 'status': 'DONE', 'flags': ['GPS_MISMATCH', 'LATE'], 'review_status': 'PENDING'},
    'files': [
      for (final (i, tag) in const ['MEAL_BEFORE', 'MEAL_AFTER', 'MOBILITY'].indexed)
        {
          'id': 'f$i',
          'kind': i == 2 ? 'VIDEO' : 'PHOTO',
          'tag': tag,
          'captured_at': '2026-12-09T07:3$i:00.000Z',
          'gps': true,
          'gps_mismatch': i == 1,
        },
    ],
  });
  return g;
}

Map<String, dynamic> summaryJson() => _copy({
      'date': '2026-12-09',
      'total': 16,
      'done': 3,
      'missed': 0,
      'skipped': 1,
      'pending': 12,
      'with_proof': 1,
      'flagged': 1,
      'score': 75,
      'missed_tasks': [],
      'flagged_tasks': [
        {'id': '507a', 'time': '04:00', 'title': 'Night check', 'flags': ['PARTIAL_PROOF']},
      ],
    });

Map<String, dynamic> auditJson() => _copy({
      'items': [
        {
          'at': '2026-12-08T21:12:54.626Z',
          'event': 'SKIPPED',
          'task': {'id': '674c', 'title': 'Sponge bath', 'time': '07:30', 'date': '2026-12-09', 'type': 'ACTIVITY', 'removed': false},
          'actor': {'role': 'STAFF', 'name': 'Asha Test Nurse'},
          'payload': {'reason': 'Patient sleeping, will do in the evening', 'previous_status': 'PENDING'},
        },
      ],
    });

/// A JPEG (SOI + APP1 Exif + SOS) whose EXIF holds the given times.
Uint8List buildExifJpeg({String? original, String? offset, String? ifd0DateTime, bool bigEndian = false}) {
  final e = bigEndian ? Endian.big : Endian.little;
  final tiff = BytesBuilder();
  final strings = BytesBuilder(); // ASCII values after the IFDs
  ByteData u16(int v) => ByteData(2)..setUint16(0, v, e);
  ByteData u32(int v) => ByteData(4)..setUint32(0, v, e);
  List<int> b(ByteData d) => d.buffer.asUint8List();

  final ifd0 = <(int, String?)>[(0x0132, ifd0DateTime), (0x8769, null)].where((t) => t.$1 == 0x8769 || t.$2 != null).toList();
  final exif = <(int, String)>[
    if (original != null) (0x9003, original),
    if (offset != null) (0x9011, offset),
  ];
  const ifd0At = 8;
  final ifd0Size = 2 + ifd0.length * 12 + 4;
  final exifAt = ifd0At + ifd0Size;
  final exifSize = 2 + exif.length * 12 + 4;
  var dataAt = exifAt + exifSize;

  List<int> asciiEntry(int tag, String value) {
    final bytes = [...ascii.encode(value), 0];
    final entry = [...b(u16(tag)), ...b(u16(2)), ...b(u32(bytes.length))];
    if (bytes.length <= 4) {
      entry.addAll([...bytes, ...List.filled(4 - bytes.length, 0)]);
    } else {
      entry.addAll(b(u32(dataAt)));
      strings.add(bytes);
      dataAt += bytes.length;
    }
    return entry;
  }

  tiff
    ..add(bigEndian ? [0x4D, 0x4D] : [0x49, 0x49])
    ..add(b(u16(42)))
    ..add(b(u32(ifd0At)))
    ..add(b(u16(ifd0.length)));
  for (final (tag, value) in ifd0) {
    tiff.add(tag == 0x8769 ? [...b(u16(tag)), ...b(u16(4)), ...b(u32(1)), ...b(u32(exifAt))] : asciiEntry(tag, value!));
  }
  tiff
    ..add(b(u32(0)))
    ..add(b(u16(exif.length)));
  for (final (tag, value) in exif) {
    tiff.add(asciiEntry(tag, value));
  }
  tiff
    ..add(b(u32(0)))
    ..add(strings.takeBytes());

  final payload = [...ascii.encode('Exif'), 0, 0, ...tiff.takeBytes()];
  final len = payload.length + 2;
  return Uint8List.fromList([
    0xFF, 0xD8, // SOI
    0xFF, 0xE1, len >> 8, len & 0xFF, ...payload,
    0xFF, 0xDA, 0x00, 0x02, // SOS
    0xFF, 0xD9,
  ]);
}
