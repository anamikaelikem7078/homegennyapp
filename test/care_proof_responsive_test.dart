// Layout and behaviour of the care-proof screens on every device class:
// the smallest phone, a phone at the largest text scale, a large phone,
// landscape, a tablet and a desktop window (the last two through the app's
// ResponsiveFrame, as in production). Data comes from the brief's samples.
//
//   flutter test test/care_proof_responsive_test.dart
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:homegennyapp/core/localization/generated/app_localizations.dart';
import 'package:homegennyapp/core/presentation/responsive_frame.dart';
import 'package:homegennyapp/core/theme/app_theme.dart';
import 'package:homegennyapp/design_system/design_system.dart';
import 'package:homegennyapp/features/care/domain/care_models.dart';
import 'package:homegennyapp/features/care/domain/cook_models.dart';
import 'package:homegennyapp/features/care/presentation/care_providers.dart';
import 'package:homegennyapp/features/client/presentation/screens/care/client_care_proof_screens.dart';
import 'package:homegennyapp/features/client/presentation/screens/care/client_care_screens.dart';
import 'package:homegennyapp/features/client/presentation/screens/care/client_cook_screens.dart';
import 'package:homegennyapp/features/staff/presentation/screens/care/staff_care_screens.dart';
import 'package:homegennyapp/features/staff/presentation/screens/care/staff_cook_screens.dart';

import 'fixtures/care_proof_fixtures.dart';
import 'helpers/real_fonts.dart';

const _viewports = <(String, Size, double)>[
  ('320x568 small phone', Size(320, 568), 1.0),
  ('360x740 text x1.3', Size(360, 740), 1.3),
  ('414x896 large phone x1.3', Size(414, 896), 1.3),
  ('740x360 landscape', Size(740, 360), 1.0),
  ('1024x768 tablet', Size(1024, 768), 1.0),
  ('1440x900 desktop', Size(1440, 900), 1.0),
];

const _pid = '327fadf5-0000';

// 1×1 transparent PNG for proof thumbnails.
final _png = Uint8List.fromList(const [
  0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 0x00, 0x00, 0x00, 0x0D, 0x49, 0x48, 0x44, 0x52, //
  0x00, 0x00, 0x00, 0x01, 0x00, 0x00, 0x00, 0x01, 0x08, 0x06, 0x00, 0x00, 0x00, 0x1F, 0x15, 0xC4,
  0x89, 0x00, 0x00, 0x00, 0x0D, 0x49, 0x44, 0x41, 0x54, 0x78, 0x9C, 0x63, 0x00, 0x01, 0x00, 0x00,
  0x05, 0x00, 0x01, 0x0D, 0x0A, 0x2D, 0xB4, 0x00, 0x00, 0x00, 0x00, 0x49, 0x45, 0x4E, 0x44, 0xAE,
  0x42, 0x60, 0x82,
]);

CarePlanView _planView() => CarePlanView.fromJson({
      'placement_id': _pid,
      'staff': {'name': 'Asha Test Nurse', 'series': 'SKILLED_CARE'},
      'staff_acknowledged_at': '2026-12-09T03:00:00.000Z',
      'plan': {
        'id': 'plan-2',
        'version': 2,
        'created_by_role': 'RM',
        'created_by_name': 'Ravi Menon',
        'patient': {'name': 'Ramesh Kumar', 'age': 78, 'allergies': ['Penicillin']},
        'medications': [
          {'id': 'm1', 'name': 'Metformin', 'dose': '500', 'unit': 'mg', 'times': ['08:00', '20:00'], 'food_relation': 'AFTER'},
          {'id': 'm2', 'name': 'Vitamin D3', 'dose': '60000 IU', 'times': ['10:00'], 'frequency': 'WEEKLY', 'days_of_week': [3]},
          {'id': 'm3', 'name': 'Folic acid', 'dose': '5', 'unit': 'mg', 'times': ['09:00'], 'frequency': 'ALTERNATE', 'start_date': '2026-12-01'},
        ],
        'night_checks': true,
      },
      'versions': [
        {'version': 2, 'status': 'ACTIVE', 'created_by_role': 'RM', 'changes': [{'type': 'X', 'text': 'Medicine added: Folic acid 5 mg'}]},
        {'version': 1, 'status': 'OLD', 'created_by_role': 'CLIENT', 'changes': []},
      ],
    });

CareDay _day() {
  final p = staffTodayJson()['placements'][0] as Map<String, dynamic>;
  final tasks = [
    ...p['tasks'] as List,
    {...medicineTaskJson(), 'id': 'missed-med', 'status': 'MISSED', 'flags': ['MISSED']},
  ];
  return CareDay.fromJson({'date': '2026-12-09', 'summary': p['summary'], 'tasks': tasks});
}

final _overrides = <Override>[
  staffCareTodayProvider.overrideWith((ref) async => StaffCareToday.fromJson(staffTodayJson())),
  staffScoreProvider.overrideWith((ref, _) async => StaffScore.fromJson({
        ...staffScoreJson(),
        'placements': [
          {...(staffScoreJson()['placements'] as List).first as Map<String, dynamic>, 'days': weekScoreDays()},
        ],
      })),
  careFileBytesProvider.overrideWith((ref, _) async => _png),
  carePlanProvider.overrideWith((ref, _) async => _planView()),
  careDayProvider.overrideWith((ref, _) async => _day()),
  careSummaryProvider.overrideWith((ref, _) async => CareDailySummary.fromJson(summaryJson())),
  careGalleryProvider.overrideWith((ref, _) async => CareGallery.fromJson(busyGalleryJson())),
  placementScoreProvider.overrideWith((ref, _) async => PlacementScore.fromJson({
        'staff': {'id': 's1', 'name': 'Asha Test Nurse'},
        'average': 78,
        'escalate_below': 80,
        'days': weekScoreDays(),
      })),
  careAuditProvider.overrideWith((ref, _) async => CareAuditTrail.fromJson({
        'items': [
          ...(auditJson()['items'] as List),
          {'at': '2026-12-09T03:30:00.000Z', 'event': 'MISSED', 'task': {'title': 'Metformin 500 mg · after food'}, 'actor': {'role': 'SYSTEM'}},
          {'at': '2026-12-09T04:00:00.000Z', 'event': 'REVIEWED', 'task': {'title': 'Night check'}, 'actor': {'role': 'RM', 'name': 'Ravi Menon'}, 'payload': {'decision': 'EXCEPTION', 'note': 'Power cut at night'}},
        ],
      })),
  clientFoodProfileProvider.overrideWith((ref) async => ClientFoodProfileView.fromJson({
        'profile': {
          'id': 'fp',
          'version': 3,
          'diet_type': 'VEG',
          'allergies': ['Peanuts', 'Mustard'],
          'intolerances': ['Lactose'],
          'food_med_interactions': ['Grapefruit (with BP medicine)'],
          'restricted': ['Sugar'],
          'texture': 'SOFT',
        },
      })),
  cookTodayProvider.overrideWith((ref) async => CookToday.fromJson({
        'date': '2026-12-09',
        'placements': [
          {
            'placement_id': _pid,
            'client': {'name': 'Proof Test House'},
            'food_chart': (staffTodayJson()['placements'] as List).first['food_chart'],
            'allergy_ack_required': true,
          },
        ],
      })),
];

final _screens = <String, Widget Function()>{
  'StaffCareToday (food chart gate)': () => const StaffCareTodayScreen(),
  'StaffCareScore': () => const StaffCareScoreScreen(),
  'StaffCookToday (food chart gate)': () => const StaffCookTodayScreen(),
  'ClientCare (summary, missed dose)': () => const ClientCareScreen(placementId: _pid),
  'ClientCarePlan (calendar, RM edit)': () => const ClientCarePlanScreen(placementId: _pid),
  'ClientProofGallery': () => const ClientProofGalleryScreen(placementId: _pid),
  'ClientCareScore': () => const ClientCareScoreScreen(placementId: _pid),
  'ClientCareAudit': () => const ClientCareAuditScreen(placementId: _pid),
  'ClientFoodProfile (allergy step)': () => const ClientFoodProfileScreen(),
  'MedicineSheet (weekly)': () => Scaffold(
        body: Align(
          alignment: Alignment.bottomCenter,
          child: CareMedicineSheet(
            placementId: _pid,
            initial: CareMedication(name: 'Vitamin D3', dose: '60000', unit: 'IU', times: ['10:00'], frequency: 'WEEKLY', daysOfWeek: [1, 4]),
          ),
        ),
      ),
};

Future<Set<String>> _pump(WidgetTester tester, Widget screen, Size size, double scale, {List<Override> extra = const []}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);

  final overflows = <String>{};
  final previous = FlutterError.onError;
  FlutterError.onError = (d) {
    final msg = d.exceptionAsString().split('\n').first;
    // Every layout/render error counts, not only overflows.
    final at = RegExp(r'lib/[\w/]+\.dart:\d+').firstMatch(d.toString())?.group(0);
    overflows.add(at == null ? msg : '$msg ($at)');
  };
  addTearDown(() => FlutterError.onError = previous);

  final router = GoRouter(routes: [GoRoute(path: '/', builder: (_, _) => screen)]);
  await tester.pumpWidget(ProviderScope(
    overrides: [..._overrides, ...extra],
    child: ResponsiveFrame(
      child: ScreenUtilInit(
        designSize: const Size(390, 844),
        builder: (_, _) => MaterialApp.router(
          theme: AppTheme.light(),
          routerConfig: router,
          localizationsDelegates: const [
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          supportedLocales: AppLocalizations.supportedLocales,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(scale)),
            child: child!,
          ),
        ),
      ),
    ),
  ));
  for (var i = 0; i < 20; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
  // Tall pages stagger many entrance animations: let them all finish.
  await tester.pump(const Duration(seconds: 5));
  FlutterError.onError = previous;
  tester.takeException();
  return overflows;
}

DsGradientButton _button(WidgetTester tester, String label) =>
    tester.widget<DsGradientButton>(find.widgetWithText(DsGradientButton, label).first);

void main() {
  setUpAll(loadRealFonts);

  group('no overflow on any device', () {
    for (final MapEntry(key: name, value: build) in _screens.entries) {
      for (final (label, size, scale) in _viewports) {
        testWidgets('$name @ $label', (tester) async {
          final overflows = await _pump(tester, build(), size, scale);
          tester.takeException();
          for (final o in overflows) {
            // ignore: avoid_print
            print('OVERFLOW|$name|$label|$o');
          }
          expect(overflows, isEmpty);
        });
      }
    }

    // The full checklist (food chart already acknowledged).
    for (final (label, size, scale) in _viewports) {
      testWidgets('StaffCareToday (checklist) @ $label', (tester) async {
        final overflows = await _pump(tester, const StaffCareTodayScreen(), size, scale, extra: [
          staffCareTodayProvider.overrideWith((ref) async => StaffCareToday.fromJson(staffTodayJson(ackRequired: false))),
        ]);
        tester.takeException();
        for (final o in overflows) {
          // ignore: avoid_print
          print('OVERFLOW|StaffCareToday(checklist)|$label|$o');
        }
        expect(overflows, isEmpty);
      });
    }
  });

  group('behaviour from the brief', () {
    testWidgets('food chart gate hides the checklist until acknowledged (§5)', (tester) async {
      await _pump(tester, const StaffCareTodayScreen(), const Size(390, 844), 1);
      expect(find.text('Food safety for today'), findsOneWidget);
      expect(find.text('Never give'), findsOneWidget);
      expect(find.text('Avoid / limit'), findsOneWidget);
      expect(find.text('I have read and understood'), findsOneWidget);
      expect(find.text('Lunch · Dal, Rice'), findsNothing);
    });

    testWidgets('Mark done is off while photos are missing; photo button shown (§2, §3)', (tester) async {
      await _pump(tester, const StaffCareTodayScreen(), const Size(390, 2400), 1, extra: [
        staffCareTodayProvider.overrideWith((ref) async => StaffCareToday.fromJson(staffTodayJson(ackRequired: false))),
      ]);
      expect(find.text('Take medicine photo'), findsOneWidget);
      expect(find.text('Take plate before (2 to go)'), findsOneWidget);
      expect(_button(tester, 'Mark done').onPressed, isNull);
      expect(find.text('Add the photos first, then mark done.'), findsWidgets);
      // Step 11: the server decides when photos may be missing.
      expect(find.text('Done without photo'), findsWidgets);
      await tester.tap(find.text('Done without photo').first);
      for (var i = 0; i < 10; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(find.text('Mark done without the photo?'), findsOneWidget);
      await tester.tap(find.text('Cancel'));
      for (var i = 0; i < 10; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      // Due-soon highlight, window text, Seen after a reminder.
      expect(find.text('Due in 15 min'), findsOneWidget);
      expect(find.text('Photos from 07:30 to 08:30'), findsWidgets);
      expect(find.text('Seen'), findsOneWidget);
      // Meal: red items on the card, Not eaten action, video option on the walk.
      expect(find.textContaining('Never give: Peanuts'), findsOneWidget);
      expect(find.text('Not eaten'), findsOneWidget);
      expect(find.text('Record one video instead'), findsOneWidget);
      // Flags on the night check.
      expect(find.text('Photo missing'), findsOneWidget);
      expect(find.text('Under review'), findsOneWidget);
    });

    testWidgets('client: missed-dose banner and summary (§10.2, §10.6)', (tester) async {
      await _pump(tester, const ClientCareScreen(placementId: _pid), const Size(390, 2400), 1);
      expect(find.text('Medicine dose missed: Metformin 500 mg · after food at 08:00'), findsOneWidget);
      expect(find.text('Today: 3 of 16 done · 1 with photo proof · 0 missed'), findsOneWidget);
      expect(find.text('Proof gallery'), findsOneWidget);
      expect(find.text('Audit trail'), findsOneWidget);
    });

    testWidgets('plan shows "Edited by your HomeGenny RM" and the medicine calendar (§8)', (tester) async {
      expect(await _pump(tester, const ClientCarePlanScreen(placementId: _pid), const Size(390, 3000), 1), isEmpty);
      expect(find.textContaining('Edited by your HomeGenny RM'), findsWidgets);
      expect(find.textContaining('Wed'), findsOneWidget);
      expect(find.textContaining('Every other day'), findsOneWidget);
    });

    testWidgets('audit row reads like the brief (§10.4)', (tester) async {
      await _pump(tester, const ClientCareAuditScreen(placementId: _pid), const Size(390, 844), 1);
      expect(find.textContaining('Skipped · Sponge bath · Asha Test Nurse'), findsOneWidget);
      expect(find.textContaining('HomeGenny'), findsWidgets);
      expect(find.text('Download weekly report'), findsOneWidget);
    });

    testWidgets('gallery shows capture time and location mismatch (§10.1)', (tester) async {
      await _pump(tester, const ClientProofGalleryScreen(placementId: _pid), const Size(390, 1600), 1);
      expect(find.textContaining('Taken 02:42'), findsOneWidget);
      expect(find.text('Location mismatch'), findsWidgets);
      expect(find.text('Under review'), findsOneWidget);
    });

    testWidgets('food profile: "No known allergies" clears the list (§9)', (tester) async {
      expect(await _pump(tester, const ClientFoodProfileScreen(), const Size(390, 3000), 1), isEmpty);
      expect(find.text('Other allergies'), findsOneWidget);
      await tester.tap(find.text('No known allergies'));
      await tester.pump();
      expect(find.text('Other allergies'), findsNothing);
    });
  });
}
