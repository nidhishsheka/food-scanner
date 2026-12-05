# Changelog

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
