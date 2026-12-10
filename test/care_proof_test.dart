// Care task proof: parsing of the brief's real API samples, the rules the
// app enforces before calling the server, EXIF time reading and push routing.
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:homegennyapp/common/domain/models/user_role.dart';
import 'package:homegennyapp/features/care/domain/care_models.dart';
import 'package:homegennyapp/features/care/domain/cook_models.dart';
import 'package:homegennyapp/features/care/domain/exif_time.dart';
import 'package:homegennyapp/features/care/presentation/care_push.dart';
import 'package:homegennyapp/features/care/presentation/night_check_alarms.dart';

import 'fixtures/care_proof_fixtures.dart';

void main() {
  group('Today\'s checklist (§2)', () {
    final today = StaffCareToday.fromJson(staffTodayJson());
    final p = today.placements.single;

    test('placement carries the food chart and the ack flag', () {
      expect(p.allergyAckRequired, isTrue);
      expect(p.needsFoodAck, isTrue);
      expect(p.foodChart!.version, 1);
      expect(p.foodChart!.red.map((e) => e.item), ['Peanuts', 'Lactose', 'Grapefruit (with BP medicine)']);
      expect(p.foodChart!.amber, hasLength(2));
      expect(p.foodChart!.texture, 'SOFT');
      expect(p.foodChart!.redText, 'Peanuts, Lactose, Grapefruit (with BP medicine)');
    });

    test('medicine task: proof required, window, flags, review state', () {
      final t = p.tasks.firstWhere((t) => t.isMedication);
      expect(t.proof!.required, ['MEDICINE']);
      expect(t.missingProof, ['MEDICINE']);
      expect(t.proofComplete, isFalse, reason: 'Mark Done stays off while a photo is missing');
      expect(t.windowStart, DateTime.utc(2026, 12, 9, 2));
      expect(t.windowEnd, DateTime.utc(2026, 12, 9, 3));
      expect(t.reviewStatus, 'NONE');
      expect(t.target['food_relation'], 'AFTER');
      expect(t.isOpen, isTrue);
    });

    test('done task with all photos is complete; flags parsed', () {
      final t = p.tasks.firstWhere((t) => t.isCheckin);
      expect(t.proofComplete, isTrue);
      final night = p.tasks.firstWhere((t) => t.isNightCheck);
      expect(night.flags, [CareFlag.partialProof, CareFlag.late]);
      expect(night.isLate, isTrue);
      expect(night.underReview, isTrue);
    });

    test('a meal needs two photos; walk accepts a video instead', () {
      final meal = p.tasks.firstWhere((t) => t.isMeal);
      expect(meal.missingProof, ['MEAL_BEFORE', 'MEAL_AFTER']);
      final walk = p.tasks.firstWhere((t) => t.type == 'ACTIVITY');
      expect(walk.proof!.videoInstead, isTrue);
      expect(walk.proof!.required, ['MOBILITY', 'MOBILITY']);
      expect(const CareProof(required: ['MOBILITY'], missing: ['MOBILITY'], videoInstead: true, uploaded: ['VIDEO']).complete, isTrue);
    });

    test('"Seen" is offered only after a reminder, for an open medicine', () {
      final t = CareTask.fromJson({...medicineTaskJson(), 'reminder_count': 2});
      expect(t.canAcknowledge, isTrue);
      final seen = CareTask.fromJson({...medicineTaskJson(), 'reminder_count': 2, 'acknowledged_at': '2026-12-09T02:31:00.000Z'});
      expect(seen.canAcknowledge, isFalse);
      expect(CareTask.fromJson(medicineTaskJson()).canAcknowledge, isFalse);
    });

    test('an old server without proof requires nothing', () {
      final t = CareTask.fromJson({'id': 'x', 'type': 'MEDICATION', 'status': 'PENDING'});
      expect(t.proof, isNull);
      expect(t.proofComplete, isTrue);
      expect(t.missingProof, isEmpty);
    });

    test('meal not eaten', () {
      final t = CareTask.fromJson({
        ...medicineTaskJson(),
        'type': 'MEAL',
        'status': 'DONE',
        'consumption': 'NOT_CONSUMED',
        'not_consumed_reason': 'NAUSEA',
      });
      expect(t.consumption, 'NOT_CONSUMED');
      expect(t.notConsumedReason, 'NAUSEA');
      expect(t.isOpen, isFalse);
    });
  });

  group('Upload (§3.2)', () {
    test('response parsed; flags give the right message', () {
      final f = CareFile.fromJson(uploadJson());
      expect(f.tag, 'PATIENT');
      expect(f.distanceM, 11);
      expect(f.homeKnown, isTrue);
      expect(f.savedMessage, 'Photo saved');
      final far = CareFile.fromJson({...uploadJson(), 'flags_added': ['GPS_MISMATCH']});
      expect(far.savedMessage, 'Saved — location does not match the house');
    });
  });

  group('Score (§7, §10.3)', () {
    test('staff score and colour bands', () {
      final s = StaffScore.fromJson(staffScoreJson());
      final p = s.placements.single;
      expect(p.average, 75);
      expect(p.days.single.doneWithProof, 3);
      expect(p.days.single.frozen, isFalse);
      expect(scoreBand(80), ScoreBand.good);
      expect(scoreBand(79), ScoreBand.warn);
      expect(scoreBand(70), ScoreBand.warn);
      expect(scoreBand(69), ScoreBand.bad);
      expect(scoreBand(null), ScoreBand.none);
    });

    test('placement score', () {
      final s = PlacementScore.fromJson({
        'staff': {'id': 's1', 'name': 'Asha Test Nurse'},
        'average': 75,
        'escalate_below': 80,
        'days': staffScoreJson()['placements'][0]['days'],
      });
      expect(s.staffName, 'Asha Test Nurse');
      expect(s.escalateBelow, 80);
      expect(s.days, hasLength(1));
    });
  });

  group('Family screens (§10)', () {
    test('gallery', () {
      final g = CareGallery.fromJson(galleryJson());
      final file = g.days.single.groups.single.files.single;
      expect(g.total, 1);
      expect(g.days.single.groups.single.task.type, 'PATIENT_CHECKIN');
      expect(file.gpsMismatch, isFalse);
      expect(file.capturedAt, DateTime.utc(2026, 12, 8, 21, 12, 54, 308));
    });

    test('daily summary headline', () {
      final s = CareDailySummary.fromJson(summaryJson());
      expect(s.headline('Today'), 'Today: 3 of 16 done · 1 with photo proof · 0 missed');
      expect(s.flaggedTasks.single.flags, ['PARTIAL_PROOF']);
      expect(s.score, 75);
    });

    test('audit trail', () {
      final a = CareAuditTrail.fromJson(auditJson()).items.single;
      expect(a.event, 'SKIPPED');
      expect(a.taskTitle, 'Sponge bath');
      expect(a.actorText, 'Asha Test Nurse');
      expect(a.detail, 'Patient sleeping, will do in the evening');
      final sys = AuditItem.fromJson({'event': 'MISSED', 'actor': {'role': 'SYSTEM'}});
      expect(sys.actorText, 'HomeGenny');
    });
  });

  group('Medicine calendar (§8)', () {
    test('weekly medicine round-trips with its days', () {
      final m = CareMedication.fromJson({
        'id': 'af568d9e',
        'name': 'Vitamin D3',
        'dose': '60000 IU',
        'route': 'ORAL',
        'times': ['10:00'],
        'frequency': 'WEEKLY',
        'days_of_week': [4, 1],
        'food_relation': 'ANY',
      });
      expect(m.scheduleText, 'Mon, Thu');
      expect(m.toJson()['days_of_week'], [1, 4]);
      expect(m.toJson()['frequency'], 'WEEKLY');
      expect(m.scheduleProblem, isNull);
    });

    test('rules checked before saving', () {
      expect(CareMedication(frequency: 'ALTERNATE').scheduleProblem, contains('start date'));
      expect(CareMedication(frequency: 'ALTERNATE', startDate: '2026-12-09').scheduleProblem, isNull);
      expect(CareMedication(frequency: 'WEEKLY').scheduleProblem, contains('days'));
      // Daily: no days_of_week sent.
      expect(CareMedication().toJson().containsKey('days_of_week'), isFalse);
    });

    test('plan night checks and RM edits', () {
      final plan = CarePlan.fromJson({'night_checks': true, 'created_by_role': 'RM', 'created_by_name': 'Ravi'});
      expect(plan.nightChecks, true);
      expect(plan.editedByHomeGenny, isTrue);
      expect(plan.toJson()['night_checks'], true);
      expect(CarePlan.fromJson({}).toJson()['night_checks'], 'AUTO');
      final view = CarePlanView.fromJson({
        'placement_id': 'p',
        'versions': [
          {'version': 2, 'status': 'ACTIVE', 'created_by_role': 'CLIENT'},
          {'version': 1, 'status': 'OLD', 'created_by_role': 'ADMIN'},
        ],
      });
      expect(view.versions.map((v) => v.editedByHomeGenny), [false, true]);
    });
  });

  group('Food profile (§9)', () {
    test('new fields round-trip', () {
      final p = FoodProfile.fromJson({
        'diet_type': 'VEG',
        'allergies': ['Peanuts'],
        'intolerances': ['Lactose'],
        'food_med_interactions': ['Grapefruit (with BP medicine)'],
        'restricted': ['Sugar', 'Fried food'],
        'texture': 'SOFT',
        'medical_diet_notes': 'Diabetic diet',
      });
      final j = p.toJson();
      expect(j['intolerances'], ['Lactose']);
      expect(j['food_med_interactions'], ['Grapefruit (with BP medicine)']);
      expect(j['restricted'], ['Sugar', 'Fried food']);
      expect(j['texture'], 'SOFT');
      expect(j['no_known_allergies'], false);
      expect(p.allergiesAnswered, isTrue);
      expect(p.copy().intolerances, ['Lactose']);
    });

    test('allergy step: listed, or none — never both', () {
      expect(FoodProfile().allergiesAnswered, isFalse);
      expect(FoodProfile(noKnownAllergies: true).allergiesAnswered, isTrue);
      expect(FoodProfile(allergies: ['Egg'], noKnownAllergies: true).allergyProblem, contains('not both'));
    });

    test('cook placement carries the food chart', () {
      final c = CookPlacement.fromJson({
        'placement_id': 'p',
        'client': {'name': 'House'},
        'food_chart': staffTodayJson()['placements'][0]['food_chart'],
        'allergy_ack_required': true,
      });
      expect(c.needsFoodAck, isTrue);
      expect(c.foodChart!.red, hasLength(3));
    });
  });

  group('EXIF capture time (§3.1)', () {
    test('DateTimeOriginal with offset → exact UTC', () {
      final jpeg = buildExifJpeg(original: '2026:12:09 08:01:30', offset: '+05:30');
      expect(exifCaptureTime(jpeg), DateTime.utc(2026, 12, 9, 2, 31, 30));
    });

    test('big-endian file and IFD0 DateTime fallback (local time)', () {
      final jpeg = buildExifJpeg(ifd0DateTime: '2026:12:09 08:01:30', bigEndian: true);
      expect(exifCaptureTime(jpeg), DateTime(2026, 12, 9, 8, 1, 30));
    });

    test('no EXIF, not a JPEG, garbage → null', () {
      expect(exifCaptureTime(Uint8List.fromList([0xFF, 0xD8, 0xFF, 0xDA, 0, 2])), isNull);
      expect(exifCaptureTime(Uint8List.fromList([0x89, 0x50, 0x4E, 0x47])), isNull);
      expect(exifCaptureTime(Uint8List(0)), isNull);
      expect(parseExifDateTime('0000:00:00 00:00:00'), isNull);
    });
  });

  group('Night-check alarms (§6)', () {
    StaffCareToday nights(List<Map<String, dynamic>> tasks) => StaffCareToday.fromJson({
          'date': '2026-12-09',
          'placements': [
            {'placement_id': 'p', 'client': {'name': 'Proof Test House'}, 'tasks': tasks},
          ],
        });
    Map<String, dynamic> night(String id, String time, String start, String end, {String status = 'PENDING'}) =>
        {'id': id, 'type': 'NIGHT_CHECK', 'date': '2026-12-09', 'time': time, 'status': status, 'window_start': start, 'window_end': end};

    test('one alarm per open slot still ahead, 5 min early, in order', () {
      final today = nights([
        night('n06', '06:00', '2026-12-10T00:15:00.000Z', '2026-12-10T00:45:00.000Z'),
        night('n22', '22:00', '2026-12-09T16:15:00.000Z', '2026-12-09T16:45:00.000Z'),
        night('n00', '00:00', '2026-12-09T18:15:00.000Z', '2026-12-09T18:45:00.000Z', status: 'DONE'),
        night('n02', '02:00', '2026-12-09T20:15:00.000Z', '2026-12-09T20:45:00.000Z'),
        {...medicineTaskJson(), 'id': 'med'},
      ]);
      // 23:00 IST: 22:00 has passed, 00:00 is done.
      final alarms = NightCheckAlarms.plan(today, DateTime.utc(2026, 12, 9, 17, 30));
      expect(alarms.map((a) => a.taskId), ['n02', 'n06']);
      expect(alarms.first.at, DateTime.utc(2026, 12, 9, 20, 25), reason: '02:00 IST − 5 min');
      expect(alarms.map((a) => a.id), [7000, 7001]);
      expect(alarms.first.clientName, 'Proof Test House');
    });

    test('without a window the IST date + time is used', () {
      final today = nights([
        {'id': 'n', 'type': 'NIGHT_CHECK', 'date': '2026-12-09', 'time': '22:00', 'status': 'PENDING'},
      ]);
      final a = NightCheckAlarms.plan(today, DateTime.utc(2026, 12, 9, 10)).single;
      expect(a.at, DateTime.utc(2026, 12, 9, 16, 25));
    });

    test('nothing to ring: empty list, missed or past', () {
      expect(NightCheckAlarms.plan(const StaffCareToday(date: ''), DateTime.utc(2026)), isEmpty);
      final today = nights([
        night('m', '22:00', '2026-12-09T16:15:00.000Z', '2026-12-09T16:45:00.000Z', status: 'MISSED'),
      ]);
      expect(NightCheckAlarms.plan(today, DateTime.utc(2026, 12, 9, 10)), isEmpty);
    });
  });

  group('Push routing (§1.2)', () {
    test('staff', () {
      expect(carePushRoute({'template': 'CARE_TASK_REMINDER', 'task_id': 't'}, UserRole.staff), '/staff/care/today');
      expect(carePushRoute({'template': 'CARE_PLAN_UPDATED', 'placement_id': 'p1'}, UserRole.staff), '/staff/care/p1/plan');
      expect(carePushRoute({'template': 'FOOD_PROFILE_UPDATED'}, UserRole.staff), '/staff/care/today');
    });

    test('client', () {
      for (final t in ['CARE_DOSE_MISSED', 'CARE_TASK_MISSED', 'CARE_MEAL_NOT_CONSUMED', 'CARE_DAILY_SUMMARY']) {
        expect(carePushRoute({'template': t, 'placement_id': 'p1'}, UserRole.client), '/client/care/p1', reason: t);
      }
      expect(carePushRoute({'template': 'CARE_PLAN_UPDATED', 'placement_id': 'p1'}, UserRole.client), '/client/care/p1/plan');
      expect(carePushRoute({'template': 'FOOD_PROFILE_UPDATED'}, UserRole.client), '/client/food-profile');
    });

    test('unknown or wrong role → nothing', () {
      expect(carePushRoute({'template': 'CARE_TASK_REMINDER'}, UserRole.client), isNull);
      expect(carePushRoute({'template': 'SOMETHING_ELSE'}, UserRole.staff), isNull);
      expect(carePushRoute({'template': 'CARE_DOSE_MISSED'}, UserRole.client), isNull, reason: 'no placement id');
    });
  });
}
