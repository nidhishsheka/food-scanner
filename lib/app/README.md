# app/

Wiring: the flows that connect acquisition, data and nutrition (e.g. barcode → lookup → save), and the services object the UI uses.

**Pure Dart where possible** — `lookup_service.dart` has no Flutter imports so it can be tested without a device.
