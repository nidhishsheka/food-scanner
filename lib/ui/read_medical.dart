import 'dart:io';
import 'dart:math';
import 'package:file_selector/file_selector.dart';
import 'package:path_provider/path_provider.dart';
import 'package:pdfx/pdfx.dart';
import '../acquisition/label_scanner.dart';

Future<String?> readMedical(LabelScanner scanner, String kind) async {
  Future<String> read(String path) async =>
      (await scanner.read(path)).lines.map((l) => l.text).join('\n');
  final cache = await getTemporaryDirectory();
  if (kind != 'PDF') {
    final path = await scanner.takePhoto(
      kind == 'Photo' ? PhotoSource.gallery : PhotoSource.camera,
    );
    if (path == null) return null;
    try {
      return await read(path);
    } finally {
      if (path.startsWith('${cache.path}/') && await File(path).exists()) {
        await File(path).delete();
      }
    }
  }
  final file = await openFile(
    acceptedTypeGroups: [
      const XTypeGroup(
        label: 'PDF',
        extensions: ['pdf'],
        uniformTypeIdentifiers: ['com.adobe.pdf'],
        mimeTypes: ['application/pdf'],
      ),
    ],
  );
  if (file == null) return null;
  if (await file.length() > 15 * 1024 * 1024) throw const FormatException();
  final doc = await PdfDocument.openData(await file.readAsBytes());
  final output = StringBuffer();
  try {
    if (doc.pagesCount > 10) throw const FormatException();
    for (int i = 1; i <= doc.pagesCount; i++) {
      final page = await doc.getPage(i);
      try {
        final scale = 2200 / max(page.width, page.height);
        final image = await page.render(
          width: page.width * scale,
          height: page.height * scale,
          backgroundColor: '#FFFFFF',
        );
        if (image == null) throw const FormatException();
        final dir = await cache.createTemp('review_');
        try {
          final temp = await File(
            '${dir.path}/page.jpg',
          ).writeAsBytes(image.bytes);
          output.writeln(await read(temp.path));
        } finally {
          await dir.delete(recursive: true);
        }
      } finally {
        await page.close();
      }
    }
  } finally {
    await doc.close();
  }
  return output.toString();
}
