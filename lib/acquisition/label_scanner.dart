// Photo → recognised text → label values. Pure Dart interface; the ML Kit
// implementation is mlkit_label_scanner.dart.

import 'label_entry.dart';
import 'ocr_text.dart';

enum PhotoSource { camera, gallery }

class LabelScanResult {
  const LabelScanResult({required this.lines, this.extraction});

  /// Everything the OCR engine recognised.
  final List<OcrLine> lines;

  /// Null when no nutrition table was found.
  final LabelExtraction? extraction;
}

abstract interface class LabelScanner {
  /// Returns the path of the photo, or null if the user cancelled.
  Future<String?> takePhoto(PhotoSource source);

  /// Recognises text in the photo and reads the nutrition table.
  Future<LabelScanResult> read(String imagePath);
}
