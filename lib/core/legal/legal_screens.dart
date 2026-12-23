import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../common/presentation/providers/auth_provider.dart';
import '../../design_system/design_system.dart';
import '../exceptions/exception_handler.dart';
import '../onboarding/onboarding_providers.dart';
import '../router/app_router.dart';
import '../router/app_routes.dart';
import '../utils/date_formatter.dart';
import 'consent_gate_bus.dart';
import 'legal_api.dart';
import 'legal_models.dart';

const _ink = Color(0xFF0F172A);
const _muted = Color(0xFF64748B);

/// Opens one legal text (`/legal/<slug>`).
void openLegalDocument(BuildContext context, String type) =>
    context.push(AppRoutes.legal(LegalDocType.slug(type)));

/// "Version 2 · Updated 22 Dec 2026".
String legalVersionLine(LegalDocument doc) => [
      'Version ${doc.version}',
      if (doc.updatedAt != null && doc.updatedAt!.isNotEmpty) 'Updated ${DateFormatter.day(doc.updatedAt!)}',
    ].join(' · ');

// ---------------------------------------------------------------------------
// One document
// ---------------------------------------------------------------------------

/// Terms & Conditions or Privacy Policy, as the server sends it (`body_md`
/// rendered natively — works on every platform, no web view).
class LegalDocumentScreen extends ConsumerWidget {
  const LegalDocumentScreen({super.key, required this.type});

  /// A [LegalDocType].
  final String type;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final doc = ref.watch(legalDocumentProvider(type));
    return DsPage(
      title: doc.valueOrNull?.title ?? LegalDocType.fallbackTitle(type),
      subtitle: doc.valueOrNull == null ? null : legalVersionLine(doc.valueOrNull!),
      animate: false,
      onBack: () => context.canPop() ? context.pop() : context.go(AppRoutes.splash),
      onRefresh: () async => ref.invalidate(legalDocumentProvider(type)),
      body: dsAsyncBody(
        doc,
        onRetry: () => ref.invalidate(legalDocumentProvider(type)),
        builder: (d) => [
          Container(
            padding: const EdgeInsets.fromLTRB(18, 16, 18, 20),
            decoration: dsCardDecoration(radius: 20),
            child: LegalMarkdown(d.bodyMd.trim().isNotEmpty ? d.bodyMd : htmlToMarkdownish(d.bodyHtml)),
          ),
        ],
      ),
    );
  }
}

/// A small Markdown renderer for the legal texts: `#` headings, `-`/`*`/`1.`
/// lists, paragraphs, `**bold**`, `*italic*` and `[text](url)` (shown as
/// text). Enough for what the server sends, without a package.
class LegalMarkdown extends StatelessWidget {
  const LegalMarkdown(this.source, {super.key});
  final String source;

  static final _heading = RegExp(r'^(#{1,6})\s+(.*)$');
  static final _bullet = RegExp(r'^\s*[-*+]\s+(.*)$');
  static final _numbered = RegExp(r'^\s*(\d+)[.)]\s+(.*)$');
  static final _inline = RegExp(r'\*\*(.+?)\*\*|__(.+?)__|\*(.+?)\*|_(.+?)_|\[([^\]]+)\]\([^)]*\)');

  TextStyle get _body => GoogleFonts.plusJakartaSans(fontSize: 14, height: 1.6, color: const Color(0xFF374151));

  List<InlineSpan> _spans(String text) {
    final out = <InlineSpan>[];
    var at = 0;
    for (final m in _inline.allMatches(text)) {
      if (m.start > at) out.add(TextSpan(text: text.substring(at, m.start)));
      if (m.group(1) != null || m.group(2) != null) {
        out.add(TextSpan(text: m.group(1) ?? m.group(2), style: const TextStyle(fontWeight: FontWeight.w800, color: _ink)));
      } else if (m.group(3) != null || m.group(4) != null) {
        out.add(TextSpan(text: m.group(3) ?? m.group(4), style: const TextStyle(fontStyle: FontStyle.italic)));
      } else {
        out.add(TextSpan(text: m.group(5), style: const TextStyle(color: AppColors.primary, fontWeight: FontWeight.w700)));
      }
      at = m.end;
    }
    if (at < text.length) out.add(TextSpan(text: text.substring(at)));
    return out;
  }

  @override
  Widget build(BuildContext context) {
    final blocks = <Widget>[];
    final paragraph = <String>[];

    void flush() {
      if (paragraph.isEmpty) return;
      blocks.add(Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Text.rich(TextSpan(children: _spans(paragraph.join(' ')), style: _body)),
      ));
      paragraph.clear();
    }

    for (final raw in source.replaceAll('\r\n', '\n').split('\n')) {
      final line = raw.trimRight();
      if (line.trim().isEmpty) {
        flush();
        continue;
      }
      final h = _heading.firstMatch(line.trim());
      final b = _bullet.firstMatch(line);
      final n = _numbered.firstMatch(line);
      if (h != null) {
        flush();
        final level = h.group(1)!.length;
        blocks.add(Padding(
          padding: EdgeInsets.only(top: blocks.isEmpty ? 0 : 10, bottom: 6),
          child: Text.rich(
            TextSpan(children: _spans(h.group(2)!)),
            style: GoogleFonts.plusJakartaSans(
              fontSize: level <= 1 ? 19 : (level == 2 ? 16.5 : 15),
              fontWeight: FontWeight.w800,
              height: 1.3,
              color: _ink,
            ),
          ),
        ));
      } else if (b != null || n != null) {
        flush();
        blocks.add(Padding(
          padding: const EdgeInsets.only(bottom: 6, left: 4),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(width: 22, child: Text(b != null ? '•' : '${n!.group(1)}.', style: _body)),
              Expanded(child: Text.rich(TextSpan(children: _spans(b?.group(1) ?? n!.group(2)!)), style: _body)),
            ],
          ),
        ));
      } else {
        paragraph.add(line.trim());
      }
    }
    flush();
    if (blocks.isEmpty) {
      blocks.add(Text('This document is empty.', style: _body.copyWith(color: _muted)));
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: blocks);
  }
}

/// Fallback when only `body_html` came: tags turned into Markdown-ish lines.
String htmlToMarkdownish(String html) {
  var s = html;
  s = s.replaceAllMapped(RegExp(r'<h([1-6])[^>]*>', caseSensitive: false), (m) => '\n\n${'#' * int.parse(m.group(1)!)} ');
  s = s.replaceAll(RegExp(r'<li[^>]*>', caseSensitive: false), '\n- ');
  s = s.replaceAll(RegExp(r'<br\s*/?>', caseSensitive: false), '\n');
  s = s.replaceAll(RegExp(r'</(p|h[1-6]|ul|ol|div)>', caseSensitive: false), '\n\n');
  s = s.replaceAll(RegExp(r'<(strong|b)>', caseSensitive: false), '**').replaceAll(RegExp(r'</(strong|b)>', caseSensitive: false), '**');
  s = s.replaceAll(RegExp(r'<[^>]+>'), '');
  return s
      .replaceAll('&nbsp;', ' ')
      .replaceAll('&lt;', '<')
      .replaceAll('&gt;', '>')
      .replaceAll('&quot;', '"')
      .replaceAll('&#39;', "'")
      .replaceAll('&amp;', '&');
}

// ---------------------------------------------------------------------------
// Tick with links
// ---------------------------------------------------------------------------

/// A checkbox with a sentence that links to legal texts, e.g. "I have read
/// and agree to the [Terms & Conditions] and [Privacy Policy]".
class LegalAgreeTick extends StatelessWidget {
  const LegalAgreeTick({
    super.key,
    required this.value,
    required this.onChanged,
    required this.parts,
  });

  final bool value;
  final ValueChanged<bool> onChanged;

  /// Plain text (`(text, null)`) and links (`(label, LegalDocType)`), in order.
  final List<(String, String?)> parts;

  @override
  Widget build(BuildContext context) {
    final style = GoogleFonts.plusJakartaSans(fontSize: 13.5, height: 1.45, fontWeight: FontWeight.w600, color: _ink);
    return Material(
      color: value ? AppColors.success.withValues(alpha: 0.06) : Colors.white,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () => onChanged(!value),
        child: Container(
          padding: const EdgeInsets.fromLTRB(6, 8, 14, 8),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: value ? AppColors.success.withValues(alpha: 0.4) : AppColors.lightBorder),
          ),
          child: Row(
            children: [
              Checkbox(
                value: value,
                onChanged: (v) => onChanged(v ?? false),
                activeColor: AppColors.success,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(5)),
              ),
              Expanded(
                child: Text.rich(
                  TextSpan(
                    style: style,
                    children: [
                      for (final (text, type) in parts)
                        if (type == null)
                          TextSpan(text: text)
                        else
                          WidgetSpan(
                            alignment: PlaceholderAlignment.baseline,
                            baseline: TextBaseline.alphabetic,
                            child: GestureDetector(
                              onTap: () => openLegalDocument(context, type),
                              child: Text(
                                text,
                                style: style.copyWith(
                                  color: AppColors.primary,
                                  fontWeight: FontWeight.w800,
                                  decoration: TextDecoration.underline,
                                  decorationColor: AppColors.primary,
                                ),
                              ),
                            ),
                          ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// "I agree and continue"
// ---------------------------------------------------------------------------

/// Shown right after OTP sign-up (before the profile form), on any later
/// login / app start while `consent_required` is not empty, and when a
/// write is refused with 403 `CONSENT_REQUIRED`. Lists each document still
/// to agree to with its version and a link, one tick, one button.
class ConsentScreen extends ConsumerStatefulWidget {
  const ConsentScreen({super.key, this.next});

  /// Where to go after agreeing. Null: back to where the user was.
  final String? next;

  @override
  ConsumerState<ConsentScreen> createState() => _ConsentScreenState();
}

class _ConsentScreenState extends ConsumerState<ConsentScreen> {
  bool _ticked = false;
  bool _saving = false;

  /// Already navigated away (agreed, or nothing was pending).
  bool _left = false;

  void _continue() {
    if (_left) return;
    _left = true;
    ref
      ..invalidate(onboardingProvider)
      ..invalidate(consentRequiredProvider);
    final next = widget.next;
    if (next != null && next.isNotEmpty) {
      context.go(next);
    } else if (context.canPop()) {
      context.pop();
    } else {
      context.go(ref.read(authProvider).user?.role.dashboardRoute ?? AppRoutes.splash);
    }
  }

  Future<void> _agree(List<ConsentItem> items) async {
    setState(() => _saving = true);
    try {
      final left = await ref.read(legalApiProvider).accept(items);
      if (!mounted) return;
      if (left.isEmpty) {
        _continue();
        return;
      }
      // Something new appeared meanwhile — show it.
      setState(() => _ticked = false);
      ref.invalidate(consentRequiredProvider);
    } catch (e, st) {
      if (!mounted) return;
      final f = ExceptionHandler.handle(e, st);
      if (f.errorCode == 'OLD_VERSION') {
        // A newer version was published in the meantime: reload and show it.
        setState(() => _ticked = false);
        ref
          ..invalidate(consentRequiredProvider)
          ..invalidate(legalDocumentProvider);
        context.showDsSnackBar('We have just updated these documents. Please read the new version.',
            type: DsSnackBarType.warning);
      } else {
        context.showDsSnackBar(f.message, type: DsSnackBarType.error);
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _logout() async {
    await ref.read(authProvider.notifier).logout();
    if (mounted) context.go(AppRoutes.login);
  }

  @override
  Widget build(BuildContext context) {
    final required = ref.watch(consentRequiredProvider);
    final items = required.valueOrNull;

    // Nothing pending (e.g. agreed on another device) — carry on.
    if (items != null && items.isEmpty && !_saving) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _continue();
      });
    }

    final hasTerms = items?.any((i) => i.type != LegalDocType.privacy) ?? true;
    final hasPrivacy = items?.any((i) => i.type == LegalDocType.privacy) ?? true;
    final termsType = items?.firstWhere((i) => i.type != LegalDocType.privacy, orElse: () => items.first).type ??
        LegalDocType.termsFor(ref.watch(authProvider.select((s) => s.user?.role)));

    return PopScope(
      canPop: false,
      child: DsPage(
        title: 'Before you continue',
        subtitle: 'Terms & Privacy',
        showBack: false,
        onRefresh: () async => ref.invalidate(consentRequiredProvider),
        actions: [
          DsPageAction(icon: Icons.logout_rounded, tooltip: 'Log out', onPressed: _logout),
        ],
        bottom: DsGradientButton(
          label: 'I agree and continue',
          icon: Icons.check_rounded,
          isLoading: _saving,
          onPressed: !_ticked || _saving || items == null || items.isEmpty ? null : () => _agree(items),
        ),
        body: dsAsyncBody(
          required,
          onRetry: () => ref.invalidate(consentRequiredProvider),
          builder: (list) => [
            Text(
              'Please read and agree to how HomeGenny works and how we look after your data.',
              style: GoogleFonts.plusJakartaSans(fontSize: 14, height: 1.5, color: _muted, fontWeight: FontWeight.w500),
            ),
            const SizedBox(height: 16),
            for (final item in list) _ConsentDocCard(item: item),
            const SizedBox(height: 8),
            LegalAgreeTick(
              value: _ticked,
              onChanged: (v) => setState(() => _ticked = v),
              parts: [
                ('I have read and agree to the ', null),
                if (hasTerms) ('Terms & Conditions', termsType),
                if (hasTerms && hasPrivacy) (' and ', null),
                if (hasPrivacy) ('Privacy Policy', LegalDocType.privacy),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _ConsentDocCard extends ConsumerWidget {
  const _ConsentDocCard({required this.item});
  final ConsentItem item;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final doc = ref.watch(legalDocumentProvider(item.type)).valueOrNull;
    final isPrivacy = item.type == LegalDocType.privacy;
    return DsListCard(
      icon: isPrivacy ? Icons.privacy_tip_rounded : Icons.gavel_rounded,
      title: doc?.title ?? LegalDocType.fallbackTitle(item.type),
      subtitle: doc == null ? 'Version ${item.version}' : legalVersionLine(doc),
      trailing: Text(
        'Read',
        style: GoogleFonts.plusJakartaSans(fontSize: 13, fontWeight: FontWeight.w800, color: AppColors.primary),
      ),
      onTap: () => openLegalDocument(context, item.type),
    );
  }
}

// ---------------------------------------------------------------------------
// 403 CONSENT_REQUIRED, app-wide
// ---------------------------------------------------------------------------

/// Opens the agree screen when a write is refused with 403
/// `CONSENT_REQUIRED`. Sits above the Navigator (in `AppWrapper`), so it
/// navigates through the router itself.
class ConsentGateListener extends ConsumerStatefulWidget {
  const ConsentGateListener({super.key, required this.child});
  final Widget child;

  @override
  ConsumerState<ConsentGateListener> createState() => _ConsentGateListenerState();
}

class _ConsentGateListenerState extends ConsumerState<ConsentGateListener> {
  StreamSubscription<List<ConsentItem>>? _sub;
  DateTime? _lastOpened;

  @override
  void initState() {
    super.initState();
    _sub = ConsentGateBus.instance.onConsentRequired.listen(_onRequired);
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }

  void _onRequired(List<ConsentItem> _) {
    ref
      ..invalidate(consentRequiredProvider)
      ..invalidate(onboardingProvider);
    final router = ref.read(routerProvider);
    if (router.routerDelegate.currentConfiguration.uri.path == AppRoutes.consent) return;
    // Several refused calls can land together — open the screen once.
    final now = DateTime.now();
    if (_lastOpened != null && now.difference(_lastOpened!) < const Duration(seconds: 3)) return;
    _lastOpened = now;
    router.push(AppRoutes.consent);
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
