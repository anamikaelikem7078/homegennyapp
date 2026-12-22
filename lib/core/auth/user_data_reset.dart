// Generated for QA fix WP1.5 (R14): every provider that holds one account's data.
// When the signed-in user changes (logout, or another person signs in on the
// same phone), all of them are reset, so nothing of the previous person shows.
// Services and shared lists (cities, feature switches) are left alone.
// Regenerate the list when a new per-account provider is added.
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/onboarding/onboarding_providers.dart';
import '../../features/care/presentation/care_providers.dart';
import '../../features/client/presentation/providers/attendance_approval_providers.dart';
import '../../features/client/presentation/providers/client_providers.dart';
import '../../features/staff/presentation/providers/staff_providers.dart';

void resetUserData(WidgetRef ref) {
  ref.invalidate(careAuditProvider);
  ref.invalidate(careDayProvider);
  ref.invalidate(careFileBytesProvider);
  ref.invalidate(careGalleryProvider);
  ref.invalidate(careHistoryProvider);
  ref.invalidate(carePlanProvider);
  ref.invalidate(careSummaryProvider);
  ref.invalidate(clientApprovalsProvider);
  ref.invalidate(clientAssignedStaffProvider);
  ref.invalidate(clientAttendanceHistoryFilteredProvider);
  ref.invalidate(clientAttendanceHistoryProvider);
  ref.invalidate(clientComplaintsProvider);
  ref.invalidate(clientDashboardProvider);
  ref.invalidate(clientFoodProfileProvider);
  ref.invalidate(clientInvoiceDetailProvider);
  ref.invalidate(clientInvoicesProvider);
  ref.invalidate(clientMusterRollProvider);
  ref.invalidate(clientNotificationsProvider);
  ref.invalidate(clientPaymentHistoryProvider);
  ref.invalidate(clientPendingApprovalsProvider);
  ref.invalidate(clientProfileProvider);
  ref.invalidate(clientReplacementsProvider);
  ref.invalidate(clientSnapshotProvider);
  ref.invalidate(clientStaffLocationProvider);
  ref.invalidate(clientStaffProfileProvider);
  ref.invalidate(clientStaffRequestProvider);
  ref.invalidate(clientStaffRequestsProvider);
  ref.invalidate(clientTodayAttendanceProvider);
  ref.invalidate(clientUpdatesProvider);
  ref.invalidate(clientUpdatesUnreadProvider);
  ref.invalidate(cookTodayProvider);
  ref.invalidate(mealsProvider);
  ref.invalidate(menuWeekProvider);
  ref.invalidate(onboardingProvider);
  ref.invalidate(placementFoodProfileProvider);
  ref.invalidate(placementInstructionsProvider);
  ref.invalidate(placementScoreProvider);
  ref.invalidate(staffAdvancesProvider);
  ref.invalidate(staffAgreementProvider);
  ref.invalidate(staffAttendanceHistoryProvider);
  ref.invalidate(staffBankDetailsProvider);
  ref.invalidate(staffCareTodayProvider);
  ref.invalidate(staffDashboardProvider);
  ref.invalidate(staffDeploymentProvider);
  ref.invalidate(staffDocumentProvider);
  ref.invalidate(staffDocumentsProvider);
  ref.invalidate(staffInstructionsProvider);
  ref.invalidate(staffMonthlyAttendanceProvider);
  ref.invalidate(staffNotificationsProvider);
  ref.invalidate(staffPartialSlipHtmlProvider);
  ref.invalidate(staffPartialSlipProvider);
  ref.invalidate(staffPayslipHistoryProvider);
  ref.invalidate(staffPayslipProvider);
  ref.invalidate(staffPipelineProvider);
  ref.invalidate(staffPlacementsTodayProvider);
  ref.invalidate(staffProfileProvider);
  ref.invalidate(staffQuizResultProvider);
  ref.invalidate(staffQuizStartProvider);
  ref.invalidate(staffSalarySummaryProvider);
  ref.invalidate(staffScoreProvider);
  ref.invalidate(staffTasksProvider);
  ref.invalidate(staffTodayAttendanceProvider);
  ref.invalidate(staffTrainingHomeProvider);
  ref.invalidate(staffVideoCertLocalRecordingsProvider);
  ref.invalidate(staffVideoCertProvider);
  ref.invalidate(staffVideoCertSubmittedAtProvider);
  ref.invalidate(staffVideoCertSubmittedProvider);
}
