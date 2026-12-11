import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';
import 'package:image_picker/image_picker.dart';

import 'label_parser.dart';
import 'label_scanner.dart';
import 'ocr_text.dart';

/// On-device label reading: camera or gallery photo → Google ML Kit text
/// recognition → [parseNutritionLabel]. Android and iOS only; the photo
/// never leaves the phone.
class MlKitLabelScanner implements LabelScanner {
  MlKitLabelScanner({ImagePicker? picker}) : _picker = picker ?? ImagePicker();

  final ImagePicker _picker;

  @override
  Future<String?> takePhoto(PhotoSource source) async {
    final file = await _picker.pickImage(
      source: source == PhotoSource.camera
          ? ImageSource.camera
          : ImageSource.gallery,
      // Large enough for small print, small enough to read quickly.
      maxWidth: 2400,
      maxHeight: 2400,
      imageQuality: 92,
    );
    return file?.path;
  }

  @override
  Future<LabelScanResult> read(String imagePath) async {
    final recognizer = TextRecognizer();
    try {
      final recognized = await recognizer.processImage(
        InputImage.fromFilePath(imagePath),
      );
      final lines = [
        for (final block in recognized.blocks)
          for (final line in block.lines)
            OcrLine(
              line.text,
              left: line.boundingBox.left,
              top: line.boundingBox.top,
              right: line.boundingBox.right,
              bottom: line.boundingBox.bottom,
            ),
      ];
      return LabelScanResult(
        lines: lines,
        extraction: parseNutritionLabel(lines),
      );
    } finally {
      await recognizer.close();
    }
  }
}
