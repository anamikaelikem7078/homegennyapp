import 'dart:io';

import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:printing/printing.dart';
import 'package:share_plus/share_plus.dart';

/// Saving and sharing documents (QA R8, R57 / WP1.6).
///
/// Invoice numbers such as `QEF-01/202612/0003` contain "/", which made the
/// phone try to write into a folder that does not exist, so nothing was
/// saved and nothing was said. Every name goes through [safeFileName], and
/// HTML from the server is shared as a PDF, which every phone can open.

/// [name] with the characters a file name cannot hold replaced by "-".
String safeFileName(String name) {
  final cleaned = name
      .replaceAll(RegExp(r'[\\/:*?"<>|\s]+'), '-')
      .replaceAll(RegExp(r'-{2,}'), '-')
      .replaceAll(RegExp(r'^[-.]+|[-.]+$'), '');
  return cleaned.isEmpty ? 'document' : cleaned;
}

/// Writes [bytes] to `<temp>/<safe baseName>.pdf` and opens the share sheet.
/// Throws when the file cannot be written; callers show the error.
Future<void> sharePdfBytes(List<int> bytes, {required String baseName, String? text}) async {
  final dir = await getTemporaryDirectory();
  final file = File('${dir.path}/${safeFileName(baseName)}.pdf');
  await file.writeAsBytes(bytes, flush: true);
  await SharePlus.instance.share(
    ShareParams(files: [XFile(file.path, mimeType: 'application/pdf')], text: text),
  );
}

/// Turns server HTML (invoice, attendance sheet, partial slip) into an A4 PDF
/// on the phone and opens the share sheet. Throws when it cannot.
Future<void> shareHtmlAsPdf(String html, {required String baseName, String? text}) async {
  final bytes = await Printing.convertHtml(html: html, format: PdfPageFormat.a4);
  if (bytes.isEmpty) {
    throw const FileSystemException('The PDF could not be made.');
  }
  await sharePdfBytes(bytes, baseName: baseName, text: text);
}

/// Plain words for a save or share that failed.
const String shareFailedMessage = 'Could not save the file. Please try again.';
