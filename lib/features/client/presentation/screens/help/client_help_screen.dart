import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../../../core/router/app_routes.dart';
import '../../../../../core/utils/communication_helper.dart';
import '../../../../../design_system/design_system.dart';
import '../../navigation/client_routes.dart';

const kSupportEmail = 'support@homegenny.com';
const _helpline = '+18005550199';

/// Opens the mail app to support, or copies the address when there is none.
Future<void> emailSupport(BuildContext context, {String subject = 'HomeGenny support'}) async {
  final ok = await launchUrl(Uri(scheme: 'mailto', path: kSupportEmail, queryParameters: {'subject': subject}));
  if (!ok && context.mounted) {
    await Clipboard.setData(const ClipboardData(text: kSupportEmail));
    if (context.mounted) context.showDsSnackBar('Email copied: $kSupportEmail');
  }
}

/// Help & support for families (the staff app has its own).
class ClientHelpScreen extends StatelessWidget {
  const ClientHelpScreen({super.key});

  static const _faqs = [
    (Icons.person_search_rounded, 'How do I ask for staff?',
        'Tap Request staff on the home screen and follow the steps. Your Relationship Manager shortlists candidates and you choose who comes.'),
    (Icons.event_available_rounded, 'How do I confirm attendance?',
        'Open Attendance from the home screen. Confirm the days your staff worked, or raise an issue if a day is wrong.'),
    (Icons.receipt_long_rounded, 'Where are my invoices?',
        'Open the Pay tab. Each invoice shows its charges and can be downloaded to save or share.'),
    (Icons.swap_horiz_rounded, 'Can I replace my staff?',
        'Yes. Use Replace on the home screen and tell us why; your Relationship Manager arranges a replacement.'),
  ];

  @override
  Widget build(BuildContext context) {
    return DsPage(
      title: 'Help & support',
      subtitle: 'We\'re here to help',
      onBack: () => context.canPop() ? context.pop() : context.go(ClientRoutes.profile),
      body: [
        DsGradientCard(
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const DsGlassPill('SUPPORT', icon: Icons.support_agent_rounded),
                    const SizedBox(height: 12),
                    Text(
                      'How can we help you today?',
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 21,
                        height: 1.2,
                        fontWeight: FontWeight.w800,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Chat, call or email our team.',
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 12.5,
                        height: 1.45,
                        fontWeight: FontWeight.w500,
                        color: Colors.white.withValues(alpha: 0.82),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              const DsFloatingIconTile(icon: Icons.headset_mic_rounded),
            ],
          ),
        ),
        const DsSection('Contact us'),
        DsAdaptiveGrid(
          children: [
            DsListCard(
              margin: EdgeInsets.zero,
              icon: Icons.chat_bubble_rounded,
              title: 'Chat with support',
              subtitle: 'Message our team',
              onTap: () => context.push(AppRoutes.chat),
            ),
            DsListCard(
              margin: EdgeInsets.zero,
              icon: Icons.phone_rounded,
              title: 'Call helpline',
              subtitle: 'Talk to our support team directly',
              onTap: () => CommunicationHelper.makePhoneCall(context, _helpline, recipientName: 'HomeGenny Helpline'),
            ),
            DsListCard(
              margin: EdgeInsets.zero,
              icon: Icons.mail_rounded,
              title: 'Email support',
              subtitle: kSupportEmail,
              onTap: () => emailSupport(context),
            ),
          ],
        ),
        DsSection('Frequently asked', trailing: DsPill('${_faqs.length} topics')),
        for (final (icon, q, a) in _faqs) DsExpandCard(icon: icon, title: q, child: Text(a)),
        const SizedBox(height: 8),
        const DsNote(
          title: 'Still have questions?',
          text: 'Your Relationship Manager can help with anything about your staff, attendance or invoices.',
        ),
      ],
    );
  }
}

/// The legal rows: the documents themselves aren't in the app, so say how
/// to get them instead of a row that does nothing.
void showLegalDocument(BuildContext context, String title) {
  showDialog<void>(
    context: context,
    builder: (ctx) => DsDialogCard(
      children: [
        const DsDialogIcon(icon: Icons.description_rounded, color: AppColors.iconAccent),
        const SizedBox(height: 16),
        Text(
          title,
          textAlign: TextAlign.center,
          style: GoogleFonts.plusJakartaSans(fontSize: 20, fontWeight: FontWeight.w800, color: AppColors.lightTextPrimary),
        ),
        const SizedBox(height: 10),
        Text(
          'For a copy of our $title, email $kSupportEmail and our team will send it to you.',
          textAlign: TextAlign.center,
          style: GoogleFonts.plusJakartaSans(fontSize: 14, height: 1.5, color: AppColors.lightTextSecondary),
        ),
        const SizedBox(height: 22),
        DsPrimaryButton(
          label: 'Email support',
          onPressed: () {
            Navigator.pop(ctx);
            emailSupport(context, subject: title);
          },
        ),
        const SizedBox(height: 8),
        TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Close')),
      ],
    ),
  );
}
