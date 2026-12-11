import 'package:material_ui/material_ui.dart';

import '../acquisition/label_scanner.dart';
import 'label_entry_screen.dart';
import 'services.dart';

enum _Choice { camera, gallery, typed }

/// Adds a product's label: photo (when the device can read text) or typing.
///
/// With [replace], the label screen replaces the current route (used from
/// the not-found screen, so "back" from the result goes home).
Future<void> startLabelFlow(
  BuildContext context, {
  String? barcode,
  bool replace = false,
}) async {
  final scanner = Services.of(context).labelScanner;
  final navigator = Navigator.of(context);
  final messenger = ScaffoldMessenger.of(context);

  Future<void> open(Widget screen) {
    final route = MaterialPageRoute<void>(builder: (_) => screen);
    return replace ? navigator.pushReplacement(route) : navigator.push(route);
  }

  if (scanner == null) {
    await open(LabelEntryScreen(barcode: barcode));
    return;
  }

  final choice = await showModalBottomSheet<_Choice>(
    context: context,
    showDragHandle: true,
    builder: (context) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ListTile(
            key: const Key('labelFromCamera'),
            leading: const Icon(Icons.photo_camera_outlined),
            title: const Text('Take a photo of the label'),
            subtitle: const Text(
              'Read on your phone; the photo isn\'t uploaded',
            ),
            onTap: () => Navigator.of(context).pop(_Choice.camera),
          ),
          ListTile(
            key: const Key('labelFromGallery'),
            leading: const Icon(Icons.photo_library_outlined),
            title: const Text('Choose a photo'),
            onTap: () => Navigator.of(context).pop(_Choice.gallery),
          ),
          ListTile(
            key: const Key('labelTyped'),
            leading: const Icon(Icons.keyboard_outlined),
            title: const Text('Type it in'),
            onTap: () => Navigator.of(context).pop(_Choice.typed),
          ),
        ],
      ),
    ),
  );
  if (choice == null) return;
  if (choice == _Choice.typed) {
    await open(LabelEntryScreen(barcode: barcode));
    return;
  }

  final path = await scanner.takePhoto(
    choice == _Choice.camera ? PhotoSource.camera : PhotoSource.gallery,
  );
  if (path == null || !context.mounted) return;

  showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (_) => const PopScope(
      canPop: false,
      child: AlertDialog(
        content: Row(
          children: [
            CircularProgressIndicator(),
            SizedBox(width: 20),
            Expanded(child: Text('Reading the label…')),
          ],
        ),
      ),
    ),
  );

  LabelScanResult result;
  try {
    result = await scanner.read(path);
  } on Exception {
    result = const LabelScanResult(lines: []);
  }
  navigator.pop(); // the progress dialog

  if (result.extraction == null) {
    messenger.showSnackBar(
      const SnackBar(
        content: Text(
          'Couldn\'t find a nutrition table in that photo. Type the values '
          'in, or try again closer, flat and in good light.',
        ),
      ),
    );
  }
  await open(
    LabelEntryScreen(
      barcode: barcode,
      extraction: result.extraction,
      recognizedLines: result.lines,
    ),
  );
}
