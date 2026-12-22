import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'core/constants/app_constants.dart';
import 'core/localization/generated/app_localizations.dart';
import 'core/localization/locale_provider.dart';
import 'core/presentation/app_wrapper.dart';
import 'core/presentation/responsive_frame.dart';
import 'core/router/app_router.dart';
import 'core/theme/app_theme.dart';
import 'core/theme/theme_provider.dart';
import 'common/presentation/providers/auth_provider.dart';
import 'core/auth/user_data_reset.dart';
import 'features/care/presentation/care_push.dart';
import 'features/staff/data/services/location_sharing_service.dart';
/// Root application widget.
class HomeGennyApp extends ConsumerWidget {
  const HomeGennyApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final router = ref.watch(routerProvider);
    final themeMode = ref.watch(themeModeProvider);
    final locale = ref.watch(localeProvider);

    // Logout, or another person signing in on the same phone: drop everything
    // the app held for the previous person (QA R14), and stop sharing their location.
    ref.listen<String?>(authProvider.select((s) => s.user?.id), (prev, next) {
      if (prev != null && prev != next) {
        resetUserData(ref);
        ref.read(locationSharingServiceProvider).stop();
      }
    });

    return ResponsiveFrame(
      child: ScreenUtilInit(
      designSize: const Size(390, 844),
      fontSizeResolver: ResponsiveFrame.fontSizeResolver,
      minTextAdapt: true,
      splitScreenMode: true,
      builder: (context, child) => MaterialApp.router(
        title: AppConstants.appName,
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light(),
        darkTheme: AppTheme.dark(),
        themeMode: themeMode,
        locale: locale,
        routerConfig: router,
        builder: (context, routerChild) => CarePushBinder(
          child: AppWrapper(child: routerChild ?? const SizedBox.shrink()),
        ),
        localizationsDelegates: const [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        supportedLocales: AppLocales.supported,
      ),
    ),
    );
  }
}
