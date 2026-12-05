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

**Status:** Accepted (default, 5 Dec 2026 — supersede with a new entry if you choose differently)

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
