# Changelog

## 1.0.0+10 — Release candidate

- Added evidence and context for front-of-pack claims, declared sweetener mass and serving comparisons.
- Added confirmed dietary rules, secure mobile storage, local report review, diary, limits, sensitivity testing and personalised alternatives.
- Added plan, document, widget and published-panel regression tests. See [validation status](docs/FOOD_FOR_ME.md).

## 0.17.0 — Stress-test portion limits with adjustable nutrient margins

## 0.16.0 — Rank same-category alternatives from local history

## 0.15.0 — Record blood reports and link readings to confirmed rules

## 0.14.0 — Review clinician instructions from photos, PDFs or text

## 0.13.0 — Calculate portion ceilings and check exclusions

## 0.12.0 — Log daily nutrient totals and snack entries

## 0.11.0 — Store personal profiles, allergies and dietary rules

## 0.10.0 — Explain sweetener amounts and serving sizes

## 0.9.0 — Expand marketing claim checks and manual claim selection

## 0.8.1 — Test four Indian beverage label transcriptions

## 0.8.0 — Benchmark and label check

- **Label check** on every result (docs/LABEL_AUDIT_SPEC.md, decision 020):
  - The label's numbers checked against each other (energy against protein, carbohydrate and fat; salt against sodium; sugars against carbohydrate, and so on), in plain words.
  - Nutrition claims checked against FSSAI Advertising and Claims Regulations 2018, Schedule I: sugar/fat/sodium free and low, low calorie, source of and high in protein and fibre, trans fat free, and "no added sugar" against the ingredients. Each shows the value and the rule.
  - "The label adds up" when nothing is wrong. Flags say rounding, printing or reading errors are possible.
- **Claims** read from Open Food Facts labels and from the front-of-pack photo ("Read name, brand and claims from the front"); detected claims show as chips you can remove.
- **Benchmark mode** (About → Help build the benchmark, decision 019): each label you photograph and check is kept with its photo, what the reader saw, your checked values and Open Food Facts' values. Export records and photos from About.
  - On results, "Benchmark: photograph this label" adds products already in Open Food Facts to the benchmark.
- **`scripts/evaluate_benchmark.dart`** writes `dataset/REPORT.md`, covering app exports and the CSV rows together:
  - per-field accuracy and typical error size;
  - whether the reader's confidence matches how often it's right;
  - the grade from read values against the grade from checked values;
  - how often the label check catches misreads;
  - how often Open Food Facts agrees with the pack.
- `dataset/README.md` rewritten for IPFB-100.

## 0.7.0 — Tester build

- **Score out of 100** next to the grade, on the result, history, comparison and better options. It's the Nutri-Score points on a 0–100 scale, banded so it always matches the letter (A 80–100, B 60–79, C 40–59, D 20–39, E 0–19). Missing values give a range ("38–55/100"). Decision 016, SCORING_SPEC §11.
- **Category worked out from the name** when Open Food Facts has none: juices, lassi and milk as drinks, oil/ghee/butter/nuts, cheese/paneer, red meat, and chewing gum, salt and spices as not graded. Shown as a guess you can change; per 100 ml values suggest a drink. On the label screen, "Not sure" is now "Work it out for me" and shows the guess. Decision 017.
- **Chewing gum fixed:** Open Food Facts' "Chewing gums" tag (`en:chewing-gums`) is now recognised, so gum shows "Not graded" instead of "Not enough data" (e.g. Happydent).
- **Add the missing values from the pack:** when Open Food Facts lacks values the grade needs, photograph or type the label from the result, with name, brand and category pre-filled. Your values stay in use for that barcode until Open Food Facts has at least as many. Decision 018.
- **Name and brand from a photo** of the front of the pack: the biggest text goes in as the name, and you tap which line is the name and which the brand.
- **Feedback:** a button on the home screen, a flag on every result ("Report a problem") and one in About; email or GitHub, with the app version, product, barcode, score and category filled in.
- App name "Food Scanner" and an app icon on Android and web; About links to the GitHub repository.
- `configure_platforms.dart` sets up release signing with your own key when `android/key.properties` exists (RELEASING.md).
- PRIVACY.md and About now say that Google ML Kit sends Google anonymous usage statistics.

## 0.6.0 — Milestone 6: optional AI and release preparation

- **In plain words** (optional, off by default): "Explain in plain words" and "Ask about this product" on the result screen, answered by the AI service you choose: Ollama on your own computer, OpenAI, Gemini, Groq, OpenRouter or any OpenAI-compatible service, with your own key.
- The model gets only a **facts sheet** of what the screen already shows (values that failed validation are left out), with instructions not to add numbers, health claims or advice. Every answer is **checked**: numbers that aren't in the product's data are flagged under it. Answers name the model that wrote them.
- **AI settings** screen (✨ on the home screen): service, address, model, key, test connection. Settings and key are kept in the phone's secure storage (`flutter_secure_storage`).
- **About** screen: version, methods and references, data attribution (ODbL), privacy summary, disclaimer, open-source licences.
- `configure_platforms.dart`: iOS allows HTTP on the local network only (for Ollama); `--allow-http-on-android` for the same on Android.
- Docs: `PRIVACY.md`, `CONTRIBUTING.md`, `RELEASING.md`, `docs/AI_SPEC.md`, `docs/STORE_LISTING.md`, decision 015, README rewritten.
- CI also builds a debug APK and the web app.
- `lib/ai/` is checked as a pure module by the architecture test.

## 0.5.0 — Milestone 5: comparison

- **Compare** any two products side by side (from the result screen's compare button): grade, and per-100 g values with the better one ticked, plus a plain summary ("Oats has less calories, sugars, saturated fat and salt, and more fibre and protein"). Warns when comparing different kinds of product.
- **Better options:** products in the same specific category, from your scans and Open Food Facts' best-graded products in India, all graded by this app. Shows how many products were checked. Runs only when you tap "Find better options"; works offline with your own scans.
- **Share with Open Food Facts:** for labels you entered, with a barcode. Shows exactly what will be sent, needs your consent and your own Open Food Facts account (password never stored). Debug builds use the Open Food Facts test server.
- Rules: `docs/COMPARISON_SPEC.md`. Decision 014.

## 0.4.0 — Milestone 4: food intelligence

- **At a glance:** "What to watch", "What's good" and "Worth knowing" on every result. Each item shows the number or ingredient behind it and its reference: FSSAI claim levels, ICMR-NIN 2024 reference levels, EFSA findings, ICMR-NIN Dietary Guidelines. Rules in `docs/INSIGHTS_SPEC.md`.
- **How much are you having?** Amounts for 1 serving, the whole pack, 100 g or any amount, with % of the daily reference FSSAI uses on labels (2000 kcal, 67 g fat, 22 g saturated fat, 2 g trans fat, 50 g added sugar, 2000 mg sodium).
- Small packs labelled as several servings are pointed out, with what the whole pack contains.
- **Ingredients:** parser for Indian ingredient lists (nested brackets, percentages, section headings, "Emulsifiers (322(i), 471)", "508 & 412").
- **Additives:** 724 E/INS codes with names, functions and EFSA intake findings, from the Open Food Facts additive taxonomy (ODbL), generated by `scripts/generate_additives.py`.
- **Allergens:** FSSAI list plus sesame and mustard, from ingredient names (incl. maida, atta, ghee, paneer, kaju, til…), "Contains" and "May contain" statements, sulphite additives and Open Food Facts tags. Avoids false matches like cocoa butter, coconut milk, nutmeg and buckwheat.
- Detects sugars under other names, palm oil, hydrogenated fat, refined vs whole-grain first ingredient, and "0 g added sugar" labels that list sugar.
- Label screen: pack size, ingredients, and "Read ingredients from a photo".
- Open Food Facts additive / allergen / trace tags and pack size are now stored (database schema v3, migrated automatically).

## 0.3.0 — Milestone 3: label photos

- **Photograph the nutrition label** (camera or gallery) and the app reads it on the phone with Google ML Kit. The photo isn't uploaded.
- Table reader for Indian (FSSAI-style) labels: rebuilds rows from text positions; finds the per 100 g / per 100 ml / per serve / %RDA columns by where their headers sit; reads kcal or kJ, sodium or salt, serving size; fixes look-alike characters (O→0, l→1).
- Every read value has a confidence; doubtful ones are highlighted on the check screen. Lowered for fixed characters, "<0.5" values, implausible values and energy that doesn't match the macros.
- "What the reader saw" panel with copy-as-JSON, for building the test dataset.
- `scripts/evaluate_label_reader.dart`: per-nutrient accuracy, confidence when right vs wrong, and every mistake, against `dataset/`.
- iOS minimum raised to 15.5 (ML Kit requirement); `configure_platforms.dart` sets it and the photo-library permission text.
- Decision 012: on-device reading first; a cloud vision model only if measurement says so.
- Photo reading is Android/iOS only; on web and desktop "Add the label" goes straight to typing.

## 0.2.1 — Milestone 3, part 1: enter and check labels

- Enter a nutrition label by hand: per 100 g, per 100 ml or per serving; kcal or kJ; sodium (mg) or salt (g); optional category.
- Live grade preview and validation while typing; saving is blocked until the label makes sense.
- "Enter the label" from the not-found screen; "Enter a label by hand" on the home screen for products without a barcode.
- The same screen checks values read from a photo (part 2): doubtful values are highlighted, unchanged values keep the reader as their source, edited ones become "entered by you".
- Corrections (read vs confirmed) stored locally in a new `label_corrections` table (schema v2, migrated automatically). Decision 011.
- Scanning a barcode you entered yourself shows your label directly.
- Web preview: runs in Chrome with in-memory storage.

## 0.2.0 — Milestones 1 and 2

**Specs (Milestone 1)**
- SCORING_SPEC, DATA_VALIDATION, DATABASE_SCHEMA and ARCHITECTURE written (v0.1).
- Decisions 001–003 accepted; 009 (India flags) and 010 (grade ranges) added.

**App (Milestone 2)**
- Nutri-Score 2023 engine for all categories, matching Open Food Facts on 52 reference cases.
- Grade ranges when required data is missing; "not enough data" when the range is too wide.
- Normalisation (units, per serving → per 100, salt ↔ sodium, kJ ↔ kcal) and validation (impossible values, energy cross-check).
- India reference flags (ICMR-NIN 2024, provisional).
- Data confidence (high / medium / low) and source shown for every result.
- Barcode scanning, typed barcode lookup, Open Food Facts API v2 client.
- Local SQLite storage: append-only observations, scan history, stored scores with algorithm version. Works offline for saved products.
- Result screen: grade, reasons, India flags, nutrition table per 100 g and per serving, category override.

## 0.0.1 — Milestone 0
- Project setup, CI, docs skeleton, dataset template.
