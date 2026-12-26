# Food Scanner *(working name)*

Scan a packaged food product. See what's in it, how it scores, and **why**.

Built India-first: most Indian packaged foods aren't in any open database yet, so photographing the label is a core feature, not a fallback.

> **1.0.0+10 · release candidate** — [Try the plan, report, diary and portion flow](docs/FOOD_FOR_ME.md). Clinical review, device testing and a photographic benchmark remain open.

## What it does

- **Food for me** stores confirmed dietary rules, optional report links, allergies and a food diary. Check portion ceilings, sensitivity and similar products from scan history. Mobile has document import. Browser preview uses session memory.
- **Behind the packaging** compares serving and packet amounts, shows declared sweetener percentages and separates unresolved claims from contradictions.

- **Scan a barcode** (or type it). Product data comes from Open Food Facts.
- **A score out of 100 and a grade.** Nutri-Score 2023 (A–E), computed on the phone, also shown on a 0–100 scale (A 80–100 … E 0–19), with the nutrients that moved it. Missing data gives a range, not a guess.
- **India reference levels** for salt, added sugar and energy (ICMR-NIN 2024), and FSSAI claim levels.
- **What to watch / What's good**, each with its number and reference.
- **Ingredients:** allergens, additives (724, with their function), sugars under other names, palm oil.
- **How much are you having?** Per serving, pack, 100 g or any amount, with % of the daily reference.
- **Not in Open Food Facts, or values missing?** Photograph the label (read on the phone) or type it in; you check every value. The name and brand can be read from a photo of the front, and the kind of product (drink, oil, cheese…) is worked out from the name.
- **Label check:** does the label add up, and do claims like "high protein", "low fat" or "no added sugar" meet the FSSAI conditions? Flags show the numbers and the rule.
- **Compare** two products and **find better options** in the same category.
- **Share** labels you entered with Open Food Facts (opt-in, your own account).
- **In plain words** *(optional AI)*: explanations and questions answered by the AI service you choose, from the product's facts only, with invented numbers flagged. Off by default.

- **Benchmark mode:** labels you check are kept as test cases, exported and evaluated against the reader (`scripts/evaluate_benchmark.dart`).
- **Feedback** from any result, with the product and what the app showed filled in.

No account, no ads, no analytics of its own. See [PRIVACY.md](PRIVACY.md).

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
| 6 | Optional AI and release | Plain-language explanations, docs, release preparation | Done; public release after phone testing |

## Project layout

```
lib/
  app/           flows that connect the modules (barcode → lookup → save)
  acquisition/   barcode, Open Food Facts, label OCR, manual entry
  nutrition/     normalisation, validation, scoring, explanation   (pure Dart)
  ingredients/   ingredient parsing, additives, allergens          (pure Dart)
  insights/      what to watch / what's good, with references       (pure Dart)
  compare/       comparison and alternatives                       (pure Dart)
  ai/            facts sheet, prompts, number check, AI client     (no Flutter)
  data/          local SQLite storage, secure settings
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

The app computes the **Nutri-Score 2023** grade (A–E) itself, and shows the same result as a score out of 100 (each grade keeps a band: A 80–100, B 60–79, C 40–59, D 20–39, E 0–19), from the label's values, and shows exactly which nutrients moved it. It reproduces Open Food Facts' results on all 52 of their reference test cases. When required values are missing it shows a grade range or "not enough data" rather than guessing. India-specific warnings (salt, added sugar, energy) are shown separately, against ICMR-NIN 2024 reference levels, until FSSAI's official thresholds are final.

Full rules: [docs/SCORING_SPEC.md](docs/SCORING_SPEC.md).

Alongside the grade, each product gets "What to watch / What's good / Worth knowing", checked against published Indian reference levels (FSSAI claim levels, ICMR-NIN), plus allergens, additives (with what they do) and a portion calculator. Rules: [docs/INSIGHTS_SPEC.md](docs/INSIGHTS_SPEC.md).

## Optional AI explanations

Off by default; nothing changes without it. Turn it on with the ✨ button on the home screen and pick a service: **Ollama** on your own computer (free, private), or OpenAI, Gemini, Groq, OpenRouter or any OpenAI-compatible service with your own key (stored in the phone's secure storage). Type the model name the service lists.

The model gets only the facts the result screen already shows, is told not to add numbers, health claims or advice, and every answer is checked: numbers not in the product's data are flagged under it. Details: [docs/AI_SPEC.md](docs/AI_SPEC.md). Using Ollama from a phone needs your computer's Wi-Fi address (and, on Android, `dart run scripts/configure_platforms.dart --allow-http-on-android`).

## Data

Product data and the additive data set (`lib/ingredients/additive_data.g.dart`) come from [Open Food Facts](https://world.openfoodfacts.org), available under the [Open Database License](https://opendatacommons.org/licenses/odbl/1-0/). Scores and grades are this project's own analysis, not official ratings.

## Contributing and releasing

[CONTRIBUTING.md](CONTRIBUTING.md) · [RELEASING.md](RELEASING.md) · [CHANGELOG.md](CHANGELOG.md) · [docs/](docs/README.md)

## Not medical advice

Grades and insights are general information computed from the label. They're not an official Nutri-Score label, not medical advice, and the app isn't affiliated with FSSAI, ICMR-NIN, Santé publique France or Open Food Facts. With an allergy, always read the pack.

## License

Code: [MIT](LICENSE). Open Food Facts data: [ODbL](https://opendatacommons.org/licenses/odbl/1-0/).
