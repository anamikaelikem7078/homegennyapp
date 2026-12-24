import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart' show Uint8List;
import 'package:flutter/material.dart';
import 'package:pdfx/pdfx.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../../../core/config/app_features.dart';
import '../../../../../design_system/design_system.dart';
import '../../../domain/models/staff_models.dart';
import '../../navigation/staff_routes.dart';
import '../../providers/staff_providers.dart';
import 'documents_screen.dart' show documentStatusStyle;
import 'upload_document_screen.dart';

/// Document preview with approval status.
class StaffDocumentDetailScreen extends ConsumerWidget {
  const StaffDocumentDetailScreen({super.key, required this.documentId});

  final String documentId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final document = ref.watch(staffDocumentProvider(documentId));
    // Aadhaar: both sides on one page. Null for single-file documents.
    final pair = _sidesFor(document.valueOrNull, ref.watch(staffDocumentsProvider).valueOrNull);
    final rejected = document.valueOrNull?.status == DocumentApprovalStatus.rejected;

    return DsPage(
      title: 'Document',
      onBack: () => context.canPop() ? context.pop() : context.go(StaffRoutes.documents),
      onRefresh: () async {
        ref.invalidate(staffDocumentsProvider);
        ref.invalidate(staffDocumentProvider(documentId));
      },
      bottom: rejected
          ? DsGradientButton(
              label: 'Re-upload document',
              icon: Icons.upload_file_rounded,
              onPressed: () => context.push(context.features.documentReupload ? StaffRoutes.documentReupload(documentId) : StaffRoutes.documentsUpload),
            )
          : null,
      body: dsAsyncBody(
        document,
        onRetry: () => ref.invalidate(staffDocumentProvider(documentId)),
        builder: (doc) {
          final (color, icon, label, gradient) = documentStatusStyle(doc.status);
          return [
            DsGradientCard(
              colors: gradient,
              child: Column(
                children: [
                  Container(
                    width: 84,
                    height: 100,
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(16),
                      boxShadow: [
                        BoxShadow(color: Colors.black.withValues(alpha: 0.15), blurRadius: 18, offset: const Offset(0, 8)),
                      ],
                    ),
                    child: const Icon(Icons.description_rounded, color: AppColors.iconAccent, size: 40),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    pair != null ? doc.type : doc.name,
                    textAlign: TextAlign.center,
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 19,
                      fontWeight: FontWeight.w800,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 8),
                  DsGlassPill(label.toUpperCase(), icon: icon),
                ],
              ),
            ),
            if (pair != null)
              for (final (side, d) in pair) ...[
                DsSection('$side side', trailing: d == null ? null : _statusPill(d)),
                if (d == null)
                  DsNote(
                    tone: DsNoteTone.warning,
                    title: '$side not uploaded',
                    text: 'Upload the ${side.toLowerCase()} of your ${doc.type} from Documents → Upload document.',
                  )
                else ...[
                  StaffDocumentPreview(key: ValueKey(d.id), document: d),
                  if (d.status == DocumentApprovalStatus.rejected && d.id != documentId) ...[
                    const SizedBox(height: 8),
                    DsOutlineButton(
                      label: 'Re-upload ${side.toLowerCase()}',
                      icon: Icons.upload_file_rounded,
                      onPressed: () => context.push(StaffRoutes.documentReupload(d.id)),
                    ),
                  ],
                ],
              ]
            else ...[
              const DsSection('File'),
              StaffDocumentPreview(document: doc),
            ],
            const DsSection('Details'),
            DsInfoCard(
              lines: [
                DsInfoLine(Icons.category_rounded, 'Type', doc.type),
                DsInfoLine(Icons.event_rounded, 'Uploaded', doc.uploadedAt),
                DsInfoLine(Icons.verified_rounded, 'Status', label, valueColor: color),
              ],
            ),
            const SizedBox(height: 14),
            if (doc.status == DocumentApprovalStatus.rejected)
              DsNote(
                tone: DsNoteTone.danger,
                title: 'Why it was rejected',
                text: doc.rejectionReason ?? 'Please upload a clearer copy of this document.',
              )
            else if (doc.status == DocumentApprovalStatus.pending)
              const DsNote(
                tone: DsNoteTone.warning,
                title: 'Under review',
                text: 'Verification usually takes 24–48 hours.',
              )
            else
              const DsNote(tone: DsNoteTone.success, title: 'Verified', text: 'Nothing more to do for this document.'),
          ];
        },
      ),
    );
  }
}

/// For a two-sided document: (side, latest upload of that side) for Front
/// and Back, from the full list; null otherwise.
List<(String, StaffDocument?)>? _sidesFor(StaffDocument? doc, List<StaffDocument>? all) {
  if (doc == null || all == null || !isTwoSidedDocument(doc.type)) return null;
  final labels = documentSideLabels(all);
  StaffDocument? latest(String side) {
    final ofSide = all.where((d) => d.type == doc.type && labels[d.id] == side).toList()
      ..sort((a, b) => (b.uploadedAtIso ?? '').compareTo(a.uploadedAtIso ?? ''));
    return ofSide.firstOrNull;
  }
  return [(DocumentSide.front, latest(DocumentSide.front)), (DocumentSide.back, latest(DocumentSide.back))];
}

Widget _statusPill(StaffDocument d) {
  final (color, icon, label, _) = documentStatusStyle(d.status);
  return DsPill(label, color: color, icon: icon);
}

/// The uploaded file itself: an image inline (tap to zoom) or the PDF's
/// pages. Fetched as bytes because the link needs the bearer token, which
/// an image/PDF widget can't send on its own.
class StaffDocumentPreview extends ConsumerStatefulWidget {
  const StaffDocumentPreview({super.key, required this.document});
  final StaffDocument document;

  @override
  ConsumerState<StaffDocumentPreview> createState() => _StaffDocumentPreviewState();
}

class _StaffDocumentPreviewState extends ConsumerState<StaffDocumentPreview> {
  Uint8List? _bytes;
  bool _isPdf = false;
  String? _error;
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final url = widget.document.fileUrl;
    if (url == null || url.isEmpty) {
      setState(() => _error = 'No file is attached to this document yet.');
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    final repo = ref.read(staffRepositoryProvider);
    var result = await repo.downloadDocumentFile(url);
    // Some servers answer the preview link with JSON holding a signed URL
    // instead of the file; follow it once.
    final first = result.dataOrNull;
    if (first != null && first.isNotEmpty && first.first == 0x7B /* { */) {
      final link = _signedUrl(first);
      if (link != null) result = await repo.downloadDocumentFile(link);
    }
    if (!mounted) return;
    result.fold(
      onSuccess: (b) => setState(() {
        _loading = false;
        _bytes = Uint8List.fromList(b);
        _isPdf = b.length > 4 && String.fromCharCodes(b.take(4)) == '%PDF';
      }),
      onError: (f) => setState(() {
        _loading = false;
        _error = f.message;
      }),
    );
  }

  static String? _signedUrl(List<int> body) {
    try {
      final json = jsonDecode(utf8.decode(body));
      final data = json is Map && json['data'] is Map ? json['data'] as Map : json;
      if (data is! Map) return null;
      for (final k in ['url', 'previewUrl', 'downloadUrl', 'signedUrl', 'fileUrl']) {
        if (data[k] is String && (data[k] as String).isNotEmpty) return data[k] as String;
      }
    } catch (_) {}
    return null;
  }

  void _openFull() {
    final bytes = _bytes;
    if (bytes == null) return;
    Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => _DocumentFullScreen(title: widget.document.name, bytes: bytes, isPdf: _isPdf),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final Widget child;
    if (_loading) {
      child = const SizedBox(height: 220, child: Center(child: CircularProgressIndicator()));
    } else if (_error != null) {
      child = Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          children: [
            const Icon(Icons.broken_image_rounded, color: AppColors.lightTextSecondary, size: 40),
            const SizedBox(height: 8),
            Text(
              'Could not show the file',
              style: GoogleFonts.plusJakartaSans(fontSize: 14.5, fontWeight: FontWeight.w800, color: AppColors.lightTextPrimary),
            ),
            const SizedBox(height: 4),
            Text(
              _error!,
              textAlign: TextAlign.center,
              style: GoogleFonts.plusJakartaSans(fontSize: 12.5, color: AppColors.lightTextSecondary),
            ),
            if (widget.document.fileUrl != null) ...[
              const SizedBox(height: 10),
              TextButton.icon(onPressed: _load, icon: const Icon(Icons.refresh_rounded), label: const Text('Try again')),
            ],
          ],
        ),
      );
    } else if (_bytes == null) {
      child = const SizedBox.shrink();
    } else if (_isPdf) {
      child = SizedBox(
        height: 420,
        child: Stack(
          children: [
            Positioned.fill(child: _PdfPages(bytes: _bytes!)),
            Positioned(
              right: 10,
              bottom: 10,
              child: FilledButton.tonalIcon(
                onPressed: _openFull,
                icon: const Icon(Icons.open_in_full_rounded, size: 18),
                label: const Text('Full screen'),
              ),
            ),
          ],
        ),
      );
    } else {
      child = GestureDetector(
        onTap: _openFull,
        child: Image.memory(
          _bytes!,
          height: 320,
          width: double.infinity,
          fit: BoxFit.contain,
          errorBuilder: (_, _, _) => const Padding(
            padding: EdgeInsets.all(24),
            child: Text('This file type cannot be previewed.', textAlign: TextAlign.center),
          ),
        ),
      );
    }
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: dsCardDecoration(),
      child: child,
    );
  }
}

class _PdfPages extends StatefulWidget {
  const _PdfPages({required this.bytes});
  final Uint8List bytes;

  @override
  State<_PdfPages> createState() => _PdfPagesState();
}

class _PdfPagesState extends State<_PdfPages> {
  late final _controller = PdfControllerPinch(document: PdfDocument.openData(widget.bytes));

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => PdfViewPinch(controller: _controller);
}

class _DocumentFullScreen extends StatelessWidget {
  const _DocumentFullScreen({required this.title, required this.bytes, required this.isPdf});
  final String title;
  final Uint8List bytes;
  final bool isPdf;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: isPdf ? AppColors.lightBackground : Colors.black,
      appBar: DsAppBar(title: title, showBack: true, onBack: () => Navigator.of(context).pop()),
      body: SafeArea(
        top: false,
        child: isPdf
            ? _PdfPages(bytes: bytes)
            : InteractiveViewer(maxScale: 5, child: Center(child: Image.memory(bytes))),
      ),
    );
  }
}

/// Re-upload rejected document.
class StaffDocumentReuploadScreen extends ConsumerStatefulWidget {
  const StaffDocumentReuploadScreen({super.key, required this.documentId});

  final String documentId;

  @override
  ConsumerState<StaffDocumentReuploadScreen> createState() => _StaffDocumentReuploadScreenState();
}

class _StaffDocumentReuploadScreenState extends ConsumerState<StaffDocumentReuploadScreen> {
  List<PlatformFile> _files = [];
  bool _isSubmitting = false;

  Future<void> _submit() async {
    if (_files.isEmpty) {
      context.showDsSnackBar('Select a file', type: DsSnackBarType.warning);
      return;
    }
    setState(() => _isSubmitting = true);
    final result = await ref.read(staffRepositoryProvider).reuploadDocument(widget.documentId, _files.first);
    if (!mounted) return;
    setState(() => _isSubmitting = false);
    result.fold(
      onSuccess: (_) {
        ref.invalidate(staffDocumentsProvider);
        ref.invalidate(staffDocumentProvider(widget.documentId));
        context.showDsSnackBar('Document re-uploaded', type: DsSnackBarType.success);
        context.go(StaffRoutes.documents);
      },
      onError: (f) => context.showDsSnackBar(f.message, type: DsSnackBarType.error),
    );
  }

  @override
  Widget build(BuildContext context) {
    final doc = ref.watch(staffDocumentProvider(widget.documentId)).valueOrNull;

    return DsPage(
      title: 'Re-upload document',
      subtitle: doc?.name ?? 'Submit a clear copy',
      onBack: () => context.canPop() ? context.pop() : context.go(StaffRoutes.documents),
      bottom: DsGradientButton(
        label: 'Submit for review',
        icon: Icons.send_rounded,
        isLoading: _isSubmitting,
        onPressed: _isSubmitting || _files.isEmpty ? null : _submit,
      ),
      body: [
        if (doc?.rejectionReason != null) ...[
          DsNote(tone: DsNoteTone.danger, title: 'Previous upload rejected', text: doc!.rejectionReason!),
          const SizedBox(height: 4),
        ],
        const DsSection('New file'),
        StaffFileDropBox(
          file: _files.isEmpty ? null : _files.first,
          onTap: () async {
            final files = await pickStaffDocument(context);
            if (files != null && mounted) setState(() => _files = files);
          },
          onClear: () => setState(() => _files = []),
        ),
        const DsSection('Tips for approval'),
        const DsInfoCard(
          lines: [
            DsInfoLine(Icons.light_mode_rounded, 'Lighting', 'Bright, no glare'),
            DsInfoLine(Icons.crop_free_rounded, 'Framing', 'All 4 corners visible'),
            DsInfoLine(Icons.center_focus_strong_rounded, 'Focus', 'Text sharp & readable'),
          ],
        ),
      ],
    );
  }
}
