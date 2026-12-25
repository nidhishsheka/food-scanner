# Architecture

## Rule #1

**Everything shown to the user is traceable** to its underlying data, calculation or evidence. A number without a source is a bug.

## Shape

One Flutter app. No backend (DECISIONS.md 002). Everything works offline once a product has been fetched, and scoring never needs the network.

```
             ┌──────────────── ui/ ────────────────┐
             │ home · scanner · result · history   │
             └───┬──────────────┬──────────────┬───┘
                 │              │              │
          acquisition/        data/        nutrition/   ingredients/ (M4)
          barcode, OFF,       SQLite       normalise,   compare/ (M5)
          label photo (M3)                 validate,
                 │              │          score, explain
                 └──────────────┴──────────────▲
                         both depend on nutrition models
```

## Modules and what they may import

| Module | Pure Dart | May import |
|---|---|---|
| `nutrition/` | Yes | Dart SDK only |
| `ingredients/` | Yes | `nutrition/` |
| `insights/` | Yes | `nutrition/`, `ingredients/` |
| `compare/` | Yes | `nutrition/`, `ingredients/`, `insights/` |
| `audit/` | Yes | `nutrition/`, `ingredients/` |
| `ai/` | Yes (no Flutter; `ai_client.dart` uses `http`) | `nutrition/`, `ingredients/`, `insights/`, `http` |
| `acquisition/` | No | `nutrition/`, `http`, camera/OCR plugins |
| `data/` | No | `nutrition/`, `acquisition/` models, `ai/` settings, `sqflite`, `flutter_secure_storage` |
| `app/` | Partly (`lookup_service.dart`, `alternatives_service.dart`, `feedback.dart` are pure) | `acquisition/`, `data/`, `nutrition/` |
| `ui/` | No | everything |

`test/architecture_test.dart` fails the build if a pure module imports Flutter, UI or acquisition code.

## Data flow: scanning a barcode

```
scan (mobile_scanner)
  → validate barcode checksum                      acquisition/barcode.dart
  → look up locally                                data/
  → if online: fetch Open Food Facts (API v2)      acquisition/off_client.dart
       → parse into an Observation                 acquisition/off_parser.dart
       → save (append-only)                        data/
  → normalise → validate → grade                   nutrition/
  → show result + breakdown + sources              ui/result_screen.dart
```

## Data flow: a product that isn't in Open Food Facts

```
not found → "Add the label"                        ui/not_found_screen.dart
  → photo (camera or gallery) or type it in         ui/label_flow.dart
  → ML Kit text recognition, on the device          acquisition/mlkit_label_scanner.dart
  → OCR lines → table rows → columns → values       acquisition/label_parser.dart
     each value with a confidence; low ones highlighted for checking
  → LabelDraft, live preview (normalise → validate → grade)
  → confirmLabel(): Observation + FieldCorrections  acquisition/label_entry.dart
  → save observation, category, corrections, scan  data/
  → result screen
```

Provenance: values the user leaves unchanged keep the reader's source (verified); values typed or edited are `manual` (verified). Corrections are stored on the device only (DECISIONS.md 011).

Outcomes the UI must handle:

| Situation | What the user sees |
|---|---|
| Found online | Result, source "Open Food Facts", fetch date |
| Offline, seen before | Last saved result, with the date it was saved |
| Offline, never seen | "You're offline and this product isn't saved yet" |
| Not in Open Food Facts | "Not in Open Food Facts yet" + label photo option (Milestone 3) |
| Invalid barcode | "That barcode doesn't look valid" (checksum failed) |
| Network / server error | Error with retry; cached result if available |

## Key interfaces

```dart
// acquisition — every data source produces an Observation
abstract interface class ProductSource {
  Future<LookupResult> lookup(String barcode);
}

// acquisition — photo → recognised text → label values (+ confidence)
abstract interface class LabelScanner {
  Future<String?> takePhoto(PhotoSource source);
  Future<LabelScanResult> read(String imagePath);
}

// data
abstract interface class ProductRepository {
  Future<SavedProduct?> findByBarcode(String barcode);
  Future<SavedProduct> saveObservation(Observation observation);
  Future<void> setCategoryOverride(int productId, ScoringCategory? category);
  Future<void> recordScan(SavedProduct product);
  Future<List<HistoryEntry>> history({int limit});
}

// nutrition — pure function, deterministic
GradeResult grade(NutritionFacts facts, CategoryDecision category);
```

## State management

Plain Flutter: `StatefulWidget`s and one `AppServices` object passed down through an `InheritedWidget`. No state-management package until the app needs one.

## Network

- Open Food Facts API v2: `GET https://world.openfoodfacts.org/api/v2/product/{barcode}?fields=…`
- Requests send `User-Agent: FoodScanner/<version> (open source; contact via repo)`, as OFF asks.
- Timeout 10 s. No retries in the background; the user can retry.
- Only the fields we use are requested, to keep responses small.
- Optional AI explanations (off by default): `POST {address}/chat/completions` on the OpenAI-compatible service the user picks, with their own key. Timeout 60 s. Sends only the facts sheet (`lib/ai/facts_sheet.dart`). See [AI_SPEC.md](AI_SPEC.md).

## Technology

| Need | Choice |
|---|---|
| App | Flutter (stable), `material_ui` |
| Barcode | `mobile_scanner` (ML Kit on Android, Vision on iOS) |
| HTTP | `http` |
| Storage | `sqflite` |
| Label photos | `image_picker` + `google_mlkit_text_recognition` (Android/iOS; on-device). Behind the `LabelScanner` interface |
| AI settings | `flutter_secure_storage` (Keychain / Android Keystore) |
| Opening feedback email / links | `url_launcher` |
| Exporting benchmark records | `share_plus` (records kept as files by `FileBenchmarkStore`) |

## Testing

| Layer | How |
|---|---|
| Scoring | Parity with 52 Open Food Facts test cases + edge-case tests |
| Normalisation, validation | Unit tests |
| OFF parsing | Real API v2 response fixtures |
| UI flows | Widget tests with an in-memory repository and a mocked HTTP client |
| AI | Facts sheet, prompts and grounding check unit-tested; client against a mocked HTTP client; UI with a fake AI client. No test calls a real model |
| Label reading | Synthetic Indian label layouts in tests; real accuracy with `scripts/evaluate_label_reader.dart` on `dataset/` |
