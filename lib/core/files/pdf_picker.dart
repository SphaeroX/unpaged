import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:unpaged/core/files/pdf_source.dart';

/// Lets the user choose a document (PDF or Markdown file) from the device.
abstract class PdfPicker {
  /// The chosen file, or `null` if the user cancelled.
  Future<PdfSource?> pickPdf();
}

class FilePickerPdfPicker implements PdfPicker {
  @override
  Future<PdfSource?> pickPdf() async {
    // No filter by type: Android only offers files whose provider reports
    // a matching MIME type, and Markdown files often come as plain text or
    // "unknown" (downloads; `.md` has no MIME type before Android 11).
    // What the app cannot read is turned down by the import.
    final file = await FilePicker.pickFile();
    return file == null ? null : _PlatformFileSource(file);
  }
}

/// Reads through the platform file, which also works for `content://` URIs.
class _PlatformFileSource implements PdfSource {
  new(this.file);

  final PlatformFile file;

  @override
  String get name => file.name;

  @override
  Future<Uint8List> readBytes() => file.xFile.readAsBytes();
}

final pdfPickerProvider = Provider<PdfPicker>((ref) => FilePickerPdfPicker());
