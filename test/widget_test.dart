import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:homegennyapp/app.dart';
import 'package:homegennyapp/core/di/injection.dart';
import 'package:homegennyapp/core/storage/hive_service.dart';

void main() {
  // The app reads local storage on its first frame, so it must be open
  // before the app is pumped (main() does this in bootstrap).
  final hive = HiveService();
  setUpAll(() async {
    Hive.init(Directory.systemTemp.createTempSync('hive-smoke').path);
    await hive.init();
  });

  testWidgets('HomeGenny app smoke test', (WidgetTester tester) async {
    FlutterSecureStorage.setMockInitialValues({});
    await tester.pumpWidget(
      ProviderScope(
        overrides: [hiveServiceProvider.overrideWithValue(hive)],
        child: const HomeGennyApp(),
      ),
    );
    await tester.pump();

    expect(find.byType(HomeGennyApp), findsOneWidget);
    expect(tester.takeException(), isNull);

    // Let the splash timers finish so none is left pending.
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 5));
  });
}
