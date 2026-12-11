# acquisition/

Gets product data into the app. Allowed to use Flutter, camera and network.

- Barcode scanning (Milestone 2)
- Open Food Facts client (Milestone 2)
- Label photos: `label_scanner.dart` (interface), `mlkit_label_scanner.dart` (camera + ML Kit), `label_parser.dart` (OCR lines → values with confidence), `label_evaluation.dart` (accuracy against the dataset) (Milestone 3, done)
- Manual entry and label verification: `label_entry.dart` (Milestone 3, done)

Every value it produces carries its source: `off`, `ocr_local`, `ocr_vision`, `manual`, `user_verified`.
