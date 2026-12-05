# acquisition/

Gets product data into the app. Allowed to use Flutter, camera and network.

- Barcode scanning (Milestone 2)
- Open Food Facts client (Milestone 2)
- Label-photo extraction behind one interface: `extract(image) -> fields + per-field confidence` (Milestone 3)
- Manual entry (Milestone 3)

Every value it produces carries its source: `off`, `ocr_local`, `ocr_vision`, `manual`, `user_verified`.
