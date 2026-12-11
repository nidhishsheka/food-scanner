# Food Scanner *(working name)*

Scan a packaged food product. See what's in it, how it scores, and **why**.

Built India-first: most Indian packaged foods aren't in any open database yet, so photographing the label is a core feature, not a fallback.

> **Status:** Milestone 5 done. Scan a barcode and get an explained grade; if the product isn't in Open Food Facts, photograph its nutrition label (or type it in). Label-reading accuracy on real products is measured with the dataset (see `dataset/README.md`).

## Principles

1. **Traceable.** Every number, score, warning and recommendation shown to the user can be traced to its underlying data, calculation or evidence.
2. **Honest.** "Couldn't verify this product" beats a confident score built on missing data. Incomplete data gives a grade range, not a single grade.
3. **Deterministic scoring.** The score comes from a documented, versioned algorithm ([SCORING_SPEC](docs/SCORING_SPEC.md)). AI may explain results; it never produces them.
4. **Works without extras.** Fully usable without an account, a paid API, an LLM, or (for manually entered labels) an internet connection.
5. **Useful over impressive.** Each technical component earns its place by making the app more useful.

## Roadmap

| # | Milestone | Outcome | Status |
|---|---|---|---|
| 0 | Setup | Repo, structure, CI | Done |
| 1 | Groundwork | Real-product test dataset + scoring, schema, validation and architecture specs | Specs done; dataset needs collecting |
| 2 | First end-to-end version | Barcode → Open Food Facts → explained grade, offline history | Done |
| 3 | **Label-photo fallback (MVP)** | Photograph → extract → user verifies → graded | Done; accuracy to be measured on the dataset |
| 4 | Food intelligence | Ingredients, additives, allergens, merits and demerits, polished UI | Done |
| 5 | Comparison | Side-by-side, alternatives, opt-in contributions to Open Food Facts | Done |
| 6 | Optional AI and release | Plain-language explanations, docs, public release | Next |

## Project layout

```
lib/
  app/           flows that connect the modules (barcode → lookup → save)
  acquisition/   barcode, Open Food Facts, label OCR, manual entry
  nutrition/     normalisation, validation, scoring, explanation   (pure Dart)
  ingredients/   ingredient parsing, additives, allergens          (pure Dart)
  insights/      what to watch / what's good, with references       (pure Dart)
  compare/       comparison and alternatives                       (pure Dart)
  data/          local SQLite storage
  ui/            screens and widgets
docs/            specs and decision records
dataset/         real-product test dataset (ground truth)
```

Pure-Dart modules may not import Flutter. `test/architecture_test.dart` enforces this.

## Getting started

Requires the [Flutter SDK](https://docs.flutter.dev/get-started/install) (stable channel).

```bash
git clone <this repo>
cd food_scanner
./scripts/bootstrap.sh   # first time only: generates android/ and ios/
flutter run
```

Already bootstrapped and pulled new changes? Run:

```bash
flutter pub get
dart run scripts/configure_platforms.dart   # internet permission, camera text
flutter test
```

## How the grade works

The app computes the **Nutri-Score 2023** grade (A–E) itself, from the label's values, and shows exactly which nutrients moved it. It reproduces Open Food Facts' results on all 52 of their reference test cases. When required values are missing it shows a grade range or "not enough data" rather than guessing. India-specific warnings (salt, added sugar, energy) are shown separately, against ICMR-NIN 2024 reference levels, until FSSAI's official thresholds are final.

Full rules: [docs/SCORING_SPEC.md](docs/SCORING_SPEC.md).

Alongside the grade, each product gets "What to watch / What's good / Worth knowing", checked against published Indian reference levels (FSSAI claim levels, ICMR-NIN), plus allergens, additives (with what they do) and a portion calculator. Rules: [docs/INSIGHTS_SPEC.md](docs/INSIGHTS_SPEC.md).

## Data

Product data and the additive data set (`lib/ingredients/additive_data.g.dart`) come from [Open Food Facts](https://world.openfoodfacts.org), available under the [Open Database License](https://opendatacommons.org/licenses/odbl/1-0/). Scores and grades are this project's own analysis, not official ratings.

## License

Code: [MIT](LICENSE).
