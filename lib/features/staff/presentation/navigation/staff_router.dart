import 'package:camera/camera.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/router/page_transitions.dart';
import '../../../../core/router/route_helpers.dart';
import '../../domain/models/staff_models.dart';
import '../screens/agreement/agreement_screen.dart';
import '../screens/agreement/agreement_status_screen.dart';
import '../screens/agreement/digital_signature_screen.dart';
import '../screens/attendance/attendance_history_screen.dart';
import '../screens/attendance/attendance_hub_screen.dart';
import '../screens/attendance/check_in_screen.dart';
import '../screens/attendance/check_out_screen.dart';
import '../screens/attendance/monthly_attendance_screen.dart';
import '../screens/deployment/deployment_screen.dart';
import '../screens/documents/document_detail_screen.dart';
import '../screens/documents/documents_screen.dart';
import '../screens/documents/upload_document_screen.dart';
import '../screens/help/help_screen.dart';
import '../screens/home/staff_home_screen.dart';
import '../screens/notifications/notifications_screen.dart';
import '../screens/pipeline/staff_pipeline_screen.dart';
import '../screens/profile/profile_screen.dart';
import '../screens/salary/advance_screens.dart';
import '../screens/salary/partial_slip_screens.dart';
import '../screens/salary/salary_screens.dart';
import '../screens/salary/tax_declaration_screen.dart';
import '../screens/settings/settings_screens.dart';
import '../screens/training/training_screens.dart';
import '../screens/video_certification/video_certification_screens.dart';
import '../screens/care/staff_care_screens.dart';
import '../screens/care/staff_client_updates_screen.dart';
import '../screens/care/staff_cook_screens.dart';
import '../screens/care/staff_instruction_screens.dart';
import '../../../../core/onboarding/profile_gate.dart';
import '../../../../core/router/app_routes.dart';
import '../screens/profile/staff_profile_wizard_screen.dart';
import 'staff_routes.dart';
import 'staff_shell_screen.dart';

/// Staff module GoRouter route definitions.
List<RouteBase> get staffRoutes => [
      GoRoute(
        path: StaffRoutes.dashboard,
        redirect: (_, __) => StaffRoutes.home,
      ),
      GoRoute(
        path: StaffRoutes.root,
        redirect: (_, __) => StaffRoutes.home,
      ),
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) =>
            StaffShellScreen(navigationShell: navigationShell),
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: StaffRoutes.home,
                pageBuilder: (context, state) => dsNoTransitionPage(
                  child: const StaffHomeScreen(),
                ),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: StaffRoutes.pipeline,
                pageBuilder: (context, state) => dsNoTransitionPage(
                  child: const StaffPipelineScreen(),
                ),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: StaffRoutes.attendance,
                pageBuilder: (context, state) => dsNoTransitionPage(
                  child: const StaffAttendanceHubScreen(),
                ),
              ),
            ],
          ),

          StatefulShellBranch(
            routes: [
              GoRoute(
                path: StaffRoutes.profile,
                pageBuilder: (context, state) => dsNoTransitionPage(
                  child: const StaffProfileScreen(),
                ),
              ),
            ],
          ),
        ],
      ),

      // "Complete your profile" wizard — outside the shell so it is full
      // screen; `?step=` opens it at the first missing field.
      slideRoute(
        path: AppRoutes.staffCompleteProfile,
        builder: (_, state) => StaffProfileWizardScreen(
          initialStep: int.tryParse(state.uri.queryParameters['step'] ?? '') ?? 0,
        ),
      ),

      // Home sub-routes
      slideRoute(
        path: StaffRoutes.tasksToday,
        builder: (_, __) => const StaffTodaysTasksScreen(),
      ),
      slideRoute(
        path: StaffRoutes.profileCompletion,
        builder: (_, __) => const StaffProfileCompletionScreen(),
      ),

      // Pipeline
      GoRoute(
        path: '/staff/pipeline/stage/:id',
        builder: (context, state) => StaffPipelineStageScreen(
          stageId: state.pathParameters['id']!,
        ),
      ),

      // Documents
      GoRoute(
        path: StaffRoutes.documents,
        builder: (_, __) => const StaffDocumentsScreen(),
        routes: [
          GoRoute(
            path: 'upload',
            builder: (_, __) => const ProfileGate(child: StaffUploadDocumentScreen()),
          ),
          GoRoute(
            path: ':id',
            builder: (context, state) => StaffDocumentDetailScreen(
              documentId: state.pathParameters['id']!,
            ),
            routes: [
              GoRoute(
                path: 'reupload',
                builder: (context, state) => ProfileGate(child: StaffDocumentReuploadScreen(
                  documentId: state.pathParameters['id']!,
                )),
              ),
            ],
          ),
        ],
      ),

      // Training
      GoRoute(
        path: StaffRoutes.training,
        builder: (_, __) => const StaffTrainingScreen(),
        routes: [
          GoRoute(
            path: 'material/:id',
            builder: (context, state) => StaffTrainingMaterialScreen(
              materialId: state.pathParameters['id']!,
              material: state.extra as TrainingMaterial?,
            ),
          ),
          GoRoute(
            path: 'quiz/:id',
            builder: (context, state) => ProfileGate(child: StaffQuizScreen(
              quizId: state.pathParameters['id']!,
            )),
          ),
          GoRoute(
            path: 'result/:id',
            builder: (context, state) => StaffTrainingResultScreen(
              attemptId: state.pathParameters['id']!,
            ),
          ),
        ],
      ),

      // Video certification
      GoRoute(
        path: StaffRoutes.videoCertification,
        builder: (_, __) => const StaffVideoCertificationScreen(),
        routes: [
          GoRoute(
            path: 'record',
            builder: (context, state) => ProfileGate(child: StaffRecordVideoScreen(
              promptId: state.uri.queryParameters['promptId'],
              title: state.uri.queryParameters['title'],
            )),
          ),
          GoRoute(
            path: 'preview',
            builder: (context, state) => StaffVideoPreviewScreen(
              promptId: state.uri.queryParameters['promptId'],
              videoFile: state.extra as XFile?,
            ),
          ),
          GoRoute(
            path: 'upload',
            builder: (context, state) => ProfileGate(child: StaffVideoUploadScreen(
              promptId: state.uri.queryParameters['promptId'],
              recordedFile: state.extra as XFile?,
            )),
          ),
          GoRoute(
            path: 'status/:id',
            builder: (context, state) => StaffVideoApprovalScreen(
              promptId: state.pathParameters['id']!,
            ),
          ),
        ],
      ),

      // Agreement
      GoRoute(
        path: StaffRoutes.agreement,
        builder: (_, __) => const AgreementScreen(),
        routes: [
          GoRoute(
            path: 'signature',
            builder: (_, __) => const ProfileGate(child: DigitalSignatureScreen()),
          ),
          GoRoute(
            path: 'status',
            builder: (_, __) => const AgreementStatusScreen(),
          ),
        ],
      ),

      // Deployment
      GoRoute(
        path: StaffRoutes.deployment,
        builder: (_, __) => const DeploymentScreen(),
      ),

      // Attendance detail
      GoRoute(
        path: StaffRoutes.checkIn,
        builder: (_, __) => const ProfileGate(child: StaffCheckInScreen()),
      ),
      GoRoute(
        path: StaffRoutes.checkOut,
        builder: (_, __) => const ProfileGate(child: StaffCheckOutScreen()),
      ),
      GoRoute(
        path: StaffRoutes.attendanceHistory,
        builder: (_, __) => const StaffAttendanceHistoryScreen(),
      ),
      GoRoute(
        path: StaffRoutes.monthlyAttendance,
        builder: (_, __) => const StaffMonthlyAttendanceScreen(),
      ),

      // Notifications
      GoRoute(
        path: StaffRoutes.notifications,
        builder: (_, __) => const StaffNotificationsScreen(),
      ),

      // Salary
      GoRoute(
        path: StaffRoutes.salary,
        builder: (_, state) {
          final month = int.tryParse(state.uri.queryParameters['month'] ?? '');
          final year = int.tryParse(state.uri.queryParameters['year'] ?? '');
          return StaffSalaryScreen(
            period: month != null && year != null ? SalaryPeriod(month, year) : null,
          );
        },
        routes: [
          GoRoute(
            path: 'payslip/:id',
            builder: (context, state) => StaffPayslipScreen(
              payslipId: Uri.decodeComponent(state.pathParameters['id']!),
            ),
          ),
          GoRoute(
            path: 'history',
            builder: (_, __) => const StaffSalaryHistoryScreen(),
          ),
          GoRoute(
            path: 'bank',
            builder: (_, __) => const StaffBankDetailsScreen(),
          ),
          GoRoute(
            path: 'tax',
            builder: (_, __) => const StaffTaxDeclarationScreen(),
          ),
          GoRoute(
            path: 'advance',
            builder: (_, __) => const StaffAdvancesScreen(),
            routes: [
              GoRoute(
                path: 'request',
                builder: (_, __) => const StaffAdvanceRequestScreen(),
              ),
            ],
          ),
          GoRoute(
            path: 'partial-slip',
            builder: (_, __) => const StaffPartialSlipScreen(),
            routes: [
              GoRoute(
                path: 'print',
                builder: (_, state) => StaffPartialSlipPrintScreen(
                  from: state.uri.queryParameters['from'] ?? '',
                  to: state.uri.queryParameters['to'] ?? '',
                ),
              ),
            ],
          ),
        ],
      ),

      // Settings & help
      GoRoute(
        path: StaffRoutes.settings,
        builder: (_, __) => const StaffSettingsScreen(),
        routes: [
          GoRoute(
            path: 'language',
            builder: (_, __) => const StaffLanguageSettingsScreen(),
          ),
          GoRoute(
            path: 'theme',
            builder: (_, __) => const StaffThemeSettingsScreen(),
          ),
          GoRoute(
            path: 'biometric',
            builder: (_, __) => const StaffBiometricSettingsScreen(),
          ),
          GoRoute(
            path: 'password',
            builder: (_, __) => const StaffChangePasswordScreen(),
          ),
        ],
      ),
      GoRoute(
        path: StaffRoutes.help,
        builder: (_, __) => const StaffHelpScreen(),
      ),

      // Daily care ('today' is matched before ':pid')
      GoRoute(
        path: StaffRoutes.careToday,
        builder: (_, __) => const StaffCareTodayScreen(),
      ),
      GoRoute(
        path: StaffRoutes.careScore,
        builder: (_, __) => const StaffCareScoreScreen(),
      ),
      GoRoute(
        path: '/staff/care/:pid/plan',
        builder: (_, state) => StaffCarePlanScreen(placementId: state.pathParameters['pid']!),
      ),
      GoRoute(
        path: StaffRoutes.clientUpdates,
        builder: (_, __) => const StaffClientUpdatesScreen(),
      ),
      GoRoute(
        path: StaffRoutes.instructions,
        builder: (_, __) => const StaffInstructionsScreen(),
      ),
      GoRoute(
        path: StaffRoutes.cookToday,
        builder: (_, __) => const StaffCookTodayScreen(),
      ),
      GoRoute(
        path: '/staff/cook/:pid/ratings',
        builder: (_, state) => StaffCookRatingsScreen(placementId: state.pathParameters['pid']!),
      ),
      GoRoute(
        path: '/staff/care/:pid/report',
        builder: (_, state) => ProfileGate(child: StaffCareReportScreen(
          placementId: state.pathParameters['pid']!,
          args: state.extra as StaffCareReportArgs?,
        )),
      ),
    ];
