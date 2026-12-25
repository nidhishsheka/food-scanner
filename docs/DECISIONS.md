# Decision log

Short records of decisions that shape the project. A decision is changed by adding a new entry that supersedes the old one, never by editing history.

Status: **Proposed** (needs confirmation) · **Accepted** · **Superseded by #N**

---

## 001 — Flutter for the app

**Status:** Accepted (default, 5 Dec 2026 — supersede with a new entry if you choose differently)

Flutter + Google ML Kit covers barcode scanning and on-device OCR on Android and iOS from one codebase. Alternative: React Native (Expo), which reuses existing JS/React skills. Scoring lives in the app's language (see 002), so this choice also sets the language of the scoring engine.

## 002 — No backend for the MVP; scoring runs on the device

**Status:** Accepted (default, 5 Dec 2026 — supersede with a new entry if you choose differently)

The app calls the Open Food Facts API directly, scores on the device, and stores history in local SQLite. One scoring implementation, so online and offline results can never differ. Offline use is the default, not a feature.

The only server-side piece is an optional proxy for vision-model label extraction, so no API key ships inside the app. A shared backend (FastAPI + PostgreSQL) can come later if a shared product database is needed.

## 003 — Show an A–E grade with a breakdown, not a 0–100 score

**Status:** Partly superseded by 016 (20 Dec 2026): a score out of 100 is now shown with the grade.

Nutri-Score produces points that map to grades A–E. Converting to 0–100 needs an invented mapping and suggests precision the method doesn't have. Show the grade, the breakdown of what moved it, and a grade range (e.g. "C–D") when data is incomplete.

## 004 — Nutri-Score 2023 as the scoring reference; FSSAI HFSS thresholds as separate flags

**Status:** Accepted

No custom nutrient weights. The score follows the published Nutri-Score 2023 algorithms. FSSAI's proposed high fat/sugar/salt thresholds are shown as separate warning flags, labelled as proposed until notified. The two are not merged into one "official" score. Adaptations and limitations are documented in SCORING_SPEC.md.

## 005 — AI is optional and never produces a score

**Status:** Accepted

The app is fully usable without an LLM. When enabled, AI rewords the scorer's structured explanation or extracts label text for the user to verify. It never decides a score, a warning or a recommendation.

## 006 — Every value carries its source; observations are never overwritten

**Status:** Accepted

Each nutrient value records where it came from (`off`, `ocr_local`, `ocr_vision`, `manual`, `user_verified`) and when. Each scan is stored as a dated observation linked to a product. This enables confidence indicators now and formulation history later at no extra cost.

## 007 — Licences: MIT for code, ODbL for Open Food Facts data

**Status:** Accepted

Code is MIT. Data from Open Food Facts stays under the ODbL with attribution. Any database derived from it and published must also be ODbL. Code and data are kept separate.

## 008 — Contributions to Open Food Facts are opt-in only

**Status:** Accepted

Label data is uploaded to Open Food Facts only after the user explicitly agrees, each time or via a clear setting.

## 009 — India flags use ICMR-NIN 2024 reference thresholds until FSSAI notifies final ones

**Status:** Accepted

FSSAI's front-of-pack thresholds are not final. The Supreme Court (26 Nov 2026) directed warnings based on total sugars, saturated fat and salt, with thresholds still to be set. v0.1 flags use the ICMR-NIN 2024 "nutrients of concern" thresholds that FSSAI's proposal referenced, labelled as a reference level, not an official warning. See SCORING_SPEC.md §7.

## 010 — Missing required data gives a grade range, not a guess

**Status:** Accepted

Missing required inputs are scored at their best and worst case. One grade → shown with lowered confidence; two adjacent grades → shown as a range; three or more → "Not enough data". See SCORING_SPEC.md §6.

## 011 — Label-reader corrections are kept, on the device only

**Status:** Accepted

When a user corrects values read from a label photo, the difference (read vs confirmed, per field) is stored in `label_corrections`. It measures extraction accuracy in real use and is the groundwork for the app improving with use. Nothing is uploaded; any future sharing (e.g. to Open Food Facts) needs a separate decision and explicit user consent. The grade itself never learns: it stays a fixed, versioned formula (SCORING_SPEC.md).

## 012 — Label photos are read on the device; a vision model only if measurement says so

**Status:** Accepted

Label photos are read with Google ML Kit text recognition on the phone, then parsed by our own deterministic table reader (`label_parser.dart`). The photo never leaves the device, there is no API cost, and it works offline. A cloud vision model stays behind the same `LabelScanner` interface as an option, to be added only if measurement on the real dataset (`scripts/evaluate_label_reader.dart`) shows local reading isn't good enough. Every read value is checked by the user before it's saved.

## 013 — Insights cite published reference levels; they inform, never grade

**Status:** Accepted

"What to watch / What's good" use FSSAI claim conditions (what a manufacturer may claim), ICMR-NIN 2024 reference levels, EFSA additive findings and the ICMR-NIN Dietary Guidelines, and each item names its reference. No thresholds are invented. Insights never change the grade. Allergen detection is keyword-based and always tells the user to check the pack; the app never says a product is allergen-free. Additive data comes from the Open Food Facts taxonomy under the ODbL, generated, not hand-written.

## 014 — Alternatives are graded by us; sharing needs consent and the user's own account

**Status:** Accepted

"Better options" re-grades every candidate with our own scorer so grades are comparable, and always says how many products were checked, since Open Food Facts doesn't list every product. Sharing a label with Open Food Facts is opt-in per product: the user sees exactly what will be sent, ticks consent, and signs in with their own Open Food Facts account (which the write API requires); the password is never stored. Debug builds write to the Open Food Facts test server. This implements decision 008.

## 015 — AI explanations: bring your own service, facts only, numbers checked

**Status:** Accepted. Implements decision 005.

AI explanations are off by default. The user picks any OpenAI-compatible service (Ollama on their own computer, OpenAI, Gemini, Groq, OpenRouter or another) and types the model name; the app ships no key and runs no server, so there is no cost to the project and no lock-in. The model receives only the facts sheet: what the result screen already shows (grade and its breakdown, nutrition values that passed validation, insights, ingredients and allergens) and never the history, photos or anything about the user. The system prompt forbids new numbers, health claims, medical advice and arguing with the grade. Every answer is then checked deterministically: numbers not found in the facts are listed under the answer as "Not in this product's data". Answers are labelled as AI-written, with the model's name. The API key is kept in the platform's secure storage. Grades, insights and alternatives never depend on AI.

## 016 — Show a score out of 100 alongside the grade

**Status:** Accepted (20 Dec 2026). Partly supersedes 003.

Testers think in numbers, and a number separates two products with the same letter. The score is the Nutri-Score points on a 0–100 scale, mapped linearly inside each grade's band (A 80–100, B 60–79, C 40–59, D 20–39, E 0–19), so it always agrees with the grade and is traceable to the points (SCORING_SPEC.md §11). It isn't a new formula and doesn't pretend to more precision than the points have; the letter stays next to it everywhere. Rejected: a plain linear mapping of the whole points range, which puts a grade E biscuit at 43/100 and most foods between 45 and 90.

## 017 — Guess the category from the name when nothing else says

**Status:** Accepted (20 Dec 2026)

Labels entered by hand and many Indian products on Open Food Facts have no category, and scoring a juice or ghee as a general food gives the wrong grade. When there are no category tags and the user hasn't chosen, simple whole-word rules on the product name pick the category (SCORING_SPEC.md §4.1), and values per 100 ml suggest a drink. The result says it's a guess and what it was guessed from, lowers confidence to Medium, and the user can change it. Open Food Facts tags and the user's choice always win. No machine learning: the rules are readable, testable and wrong in predictable ways.

## 018 — Values the user adds win over an incomplete Open Food Facts entry

**Status:** Accepted (20 Dec 2026)

When Open Food Facts lacks values the grade needs, the result offers "Add the missing values from the pack". The user's label is saved as a new observation for the same barcode (decision 006: nothing is overwritten). On later scans it is used as long as it has more of the values the grade needs than Open Food Facts does; once Open Food Facts is at least as complete, its data is used again.

## 019 — Build the benchmark inside the app

**Status:** Accepted (20 Dec 2026)

A useful benchmark needs hundreds of labels; typing each into a spreadsheet and copying recognised text by hand doesn't scale. In benchmark mode, every label the user photographs and checks is kept as a record (`ipfb-1`): the photo, the recognised lines, the user's checked values as the truth, the claims, and Open Food Facts' values for the same barcode. Records stay on the phone until exported. The checked values are only as good as the checking, so 10 % of records get a second person's review against their photos (dataset/README.md). The same evaluation covers hand-entered CSV rows. Start with 100 products and grow, rather than planning 1,000 up front.

## 020 — A label check that flags, never accuses

**Status:** Accepted (20 Dec 2026)

The app already validated labels internally but only used the results to drop bad values. Now the result shows a "Label check": consistency problems in plain words, and nutrition claims checked against FSSAI Advertising and Claims Regulations 2018, Schedule I (docs/LABEL_AUDIT_SPEC.md). Wording is deliberately neutral ("doesn't meet the FSSAI level", "doesn't add up") with the numbers and the rule shown, and a note that rounding, printing and reading errors are possible causes. Claims from photos are matched against a fixed list of wordings, shown to the user and removable before saving.

