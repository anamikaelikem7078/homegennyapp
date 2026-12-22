
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:webview_flutter/webview_flutter.dart';

import '../../../../../core/constants/api_constants.dart';
import '../../../../../core/utils/currency_formatter.dart';
import '../../../../../core/utils/share_document.dart';
import '../../../../../design_system/design_system.dart';
import '../../../domain/models/staff_models.dart';
import '../../navigation/staff_routes.dart';
import '../../providers/staff_providers.dart';

void _back(BuildContext context, String fallback) =>
    context.canPop() ? context.pop() : context.go(fallback);

String _ymd(DateTime d) => DateFormat('yyyy-MM-dd').format(d);

/// Salary for part of a month: two dates within one month, none in the future.
class StaffPartialSlipScreen extends ConsumerStatefulWidget {
  const StaffPartialSlipScreen({super.key});

  @override
  ConsumerState<StaffPartialSlipScreen> createState() => _StaffPartialSlipScreenState();
}

class _StaffPartialSlipScreenState extends ConsumerState<StaffPartialSlipScreen> {
  late DateTime _from;
  late DateTime _to;

  DateTime get _today => DateUtils.dateOnly(DateTime.now());

  PartialSlipRange get _range => (from: _ymd(_from), to: _ymd(_to));

  @override
  void initState() {
    super.initState();
    _to = _today;
    _from = DateTime(_to.year, _to.month);
  }

  /// The last day [_to] can be for a slip starting in [from]'s month.
  DateTime _lastDayFor(DateTime from) {
    final monthEnd = DateTime(from.year, from.month + 1, 0);
    return monthEnd.isAfter(_today) ? _today : monthEnd;
  }

  Future<void> _pickFrom() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _from,
      firstDate: DateTime(_today.year - 2),
      lastDate: _today,
    );
    if (picked == null) return;
    setState(() {
      _from = picked;
      final last = _lastDayFor(picked);
      // Keep the range inside one month and in order.
      if (_to.isBefore(picked) || _to.isAfter(last)) _to = last;
    });
  }

  Future<void> _pickTo() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _to,
      firstDate: _from,
      lastDate: _lastDayFor(_from),
    );
    if (picked != null) setState(() => _to = picked);
  }

  @override
  Widget build(BuildContext context) {
    final range = _range;
    final provider = staffPartialSlipProvider(range);
    final slip = ref.watch(provider);
    final format = DateFormat('d MMM yyyy');

    return DsPage(
      title: 'Slip for some days',
      subtitle: 'A statement, not a payment',
      animate: false,
      onBack: () => _back(context, StaffRoutes.salary),
      onRefresh: () async => ref.invalidate(provider),
      bottom: slip.valueOrNull == null
          ? null
          : DsGradientButton(
              label: 'View and share',
              icon: Icons.picture_as_pdf_rounded,
              onPressed: () => context.push(StaffRoutes.partialSlipPrint(range.from, range.to)),
            ),
      body: [
        Row(
          children: [
            Expanded(
              child: DsListCard(
                margin: EdgeInsets.zero,
                icon: Icons.event_rounded,
                title: format.format(_from),
                subtitle: 'From',
                trailing: const SizedBox.shrink(),
                onTap: _pickFrom,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: DsListCard(
                margin: EdgeInsets.zero,
                icon: Icons.event_rounded,
                title: format.format(_to),
                subtitle: 'To',
                trailing: const SizedBox.shrink(),
                onTap: _pickTo,
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        const DsNote(
          tone: DsNoteTone.warning,
          text: 'This shows what you earned for these days. It is a statement, not a payment.',
        ),
        const SizedBox(height: 14),
        ...dsAsyncBody(
          slip,
          onRetry: () => ref.invalidate(provider),
          builder: _slipBody,
        ),
      ],
    );
  }

  List<Widget> _slipBody(PartialSlip s) => [
        DsGradientCard(
          colors: DsGradientCard.green,
          child: Row(
            children: [
              Expanded(
                child: DsGlassStat(
                  value: CurrencyFormatter.inr(s.netSalary),
                  label: s.periodLabel.isEmpty ? 'Net for these days' : 'Net · ${s.periodLabel}',
                  icon: Icons.payments_rounded,
                ),
              ),
            ],
          ),
        ),
        if (s.lines.isNotEmpty) ...[
          const DsSection('Earned from'),
          for (final l in s.lines)
            DsListCard(
              icon: Icons.home_work_rounded,
              title: l.clientName,
              subtitle: '${l.worked} · Gross ${CurrencyFormatter.inr(l.gross)}',
              trailing: Text(
                CurrencyFormatter.inr(l.net),
                style: GoogleFonts.plusJakartaSans(fontSize: 14.5, fontWeight: FontWeight.w800, color: AppColors.lightTextPrimary),
              ),
            ),
        ],
        const DsSection('Summary'),
        DsInfoCard(
          lines: [
            DsInfoLine(Icons.trending_up_rounded, 'Gross pay', CurrencyFormatter.inr(s.grossSalary)),
            if (s.esicEmployee > 0)
              DsInfoLine(Icons.remove_circle_rounded, 'ESIC', '- ${CurrencyFormatter.inr(s.esicEmployee)}',
                  valueColor: AppColors.error),
            if (s.pfEmployee > 0)
              DsInfoLine(Icons.remove_circle_rounded, 'PF', '- ${CurrencyFormatter.inr(s.pfEmployee)}',
                  valueColor: AppColors.error),
            DsInfoLine(Icons.account_balance_wallet_rounded, 'Net', CurrencyFormatter.inr(s.netSalary),
                valueColor: AppColors.success),
            if (s.alreadyPaidEarly > 0)
              DsInfoLine(Icons.schedule_rounded, 'Already paid early', CurrencyFormatter.inr(s.alreadyPaidEarly)),
            if (s.advanceBalance > 0)
              DsInfoLine(Icons.account_balance_rounded, 'Advance still to recover', CurrencyFormatter.inr(s.advanceBalance)),
          ],
        ),
      ];
}

/// The A4 partial slip from the server (marked PARTIAL). The HTML comes
/// through the app's API client, which adds the token and renews it, so a
/// 400 shows the server's message rather than an error page in the WebView.
class StaffPartialSlipPrintScreen extends ConsumerStatefulWidget {
  const StaffPartialSlipPrintScreen({super.key, required this.from, required this.to});
  final String from;
  final String to;

  @override
  ConsumerState<StaffPartialSlipPrintScreen> createState() => _StaffPartialSlipPrintScreenState();
}

class _StaffPartialSlipPrintScreenState extends ConsumerState<StaffPartialSlipPrintScreen> {
  final _controller = WebViewController()..setBackgroundColor(Colors.white);
  String? _loaded;

  PartialSlipRange get _range => (from: widget.from, to: widget.to);

  bool _sharing = false;
  bool _pageReady = false;

  @override
  void initState() {
    super.initState();
    // The slip page takes a few seconds to draw: show a loader, not a blank screen.
    _controller.setNavigationDelegate(NavigationDelegate(
      onPageFinished: (_) {
        if (mounted) setState(() => _pageReady = true);
      },
    ));
  }

  Future<void> _share(String html) async {
    setState(() => _sharing = true);
    try {
      await shareHtmlAsPdf(
        html,
        baseName: 'partial-slip-${widget.from}-to-${widget.to}',
        text: 'Partial salary slip — ${widget.from} to ${widget.to}',
      );
    } catch (_) {
      if (mounted) context.showDsSnackBar(shareFailedMessage, type: DsSnackBarType.error);
    }
    if (mounted) setState(() => _sharing = false);
  }

  @override
  Widget build(BuildContext context) {
    final provider = staffPartialSlipHtmlProvider(_range);
    final html = ref.watch(provider);

    return html.maybeWhen(
      data: (content) {
        if (_loaded != content) {
          _loaded = content;
          _controller.loadHtmlString(content, baseUrl: ApiConstants.baseUrl);
        }
        return Scaffold(
          appBar: AppBar(
            title: const Text('Partial salary slip'),
            leading: BackButton(onPressed: () => _back(context, StaffRoutes.partialSlip)),
            actions: [
              IconButton(
                tooltip: 'Share as PDF',
                icon: _sharing
                    ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                    : const Icon(Icons.share_rounded),
                onPressed: _sharing ? null : () => _share(content),
              ),
            ],
          ),
          body: Stack(
            children: [
              WebViewWidget(controller: _controller),
              if (!_pageReady)
                const ColoredBox(
                  color: Colors.white,
                  child: Center(child: CircularProgressIndicator()),
                ),
            ],
          ),
        );
      },
      orElse: () => DsPage(
        title: 'Partial salary slip',
        onBack: () => _back(context, StaffRoutes.partialSlip),
        body: dsAsyncBody(
          html,
          onRetry: () => ref.invalidate(provider),
          builder: (_) => const [],
        ),
      ),
    );
  }
}
