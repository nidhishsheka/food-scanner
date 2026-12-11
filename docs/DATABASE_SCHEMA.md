# Database schema

**Status:** v3, implemented in `lib/data/`. Local SQLite on the device.

| Version | Milestone | Change |
|---|---|---|
| 1 | 2 | Initial tables |
| 2 | 3 | `label_corrections` |
| 3 | 4 | `observations.pack_size`, `pack_unit`, `off_tags_json` |

## Principles

1. **Observations are append-only.** A product's data is never overwritten. Each scan, import or manual entry adds a dated observation.
2. **Originals are stored as read.** Derived values (salt from sodium, per 100 from per serving) are recomputed from originals, not stored in their place.
3. **Every value has a source.**
4. **Scores carry their algorithm version** and can be recomputed at any time.

## Tables

```
products 1 ── * observations 1 ── * nutrient_values
                     │
                     └── * score_results
products 1 ── * scans
```

### `products`

| Column | Type | Notes |
|---|---|---|
| `id` | INTEGER PK | |
| `barcode` | TEXT UNIQUE NULL | Normalised digits. NULL for products without a barcode (label scans, Milestone 3) |
| `name` | TEXT NULL | Latest known name |
| `brand` | TEXT NULL | |
| `category_override` | TEXT NULL | Scoring category chosen by the user; wins over everything else |
| `created_at` | TEXT | ISO 8601 UTC |

### `observations`

One snapshot of a product's data from one source at one time.

| Column | Type | Notes |
|---|---|---|
| `id` | INTEGER PK | |
| `product_id` | INTEGER FK → products | |
| `source` | TEXT | `off`, `manual`, `ocr_local`, `ocr_vision` |
| `observed_at` | TEXT | ISO 8601 UTC |
| `product_name` | TEXT NULL | As given by this source |
| `brand` | TEXT NULL | |
| `categories_json` | TEXT NULL | JSON array of Open Food Facts category tags |
| `basis` | TEXT | `100g` or `100ml` |
| `serving_size` | REAL NULL | |
| `serving_unit` | TEXT NULL | `g` or `ml` |
| `fvl_percent` | REAL NULL | Fruit/veg/legume estimate |
| `non_nutritive_sweeteners` | INTEGER NULL | |
| `ingredients_text` | TEXT NULL | |
| `image_url` | TEXT NULL | Front image (Open Food Facts) |
| `pack_size` | REAL NULL | Net quantity of the pack |
| `pack_unit` | TEXT NULL | `g` or `ml` |
| `off_tags_json` | TEXT NULL | Open Food Facts' additive, allergen and trace tags: `{"additives": [...], "allergens": [...], "traces": [...]}` |
| `fingerprint` | TEXT | Hash of the content; a re-scan with identical content adds no new observation |
| `raw_json` | TEXT NULL | Original payload, for reprocessing and debugging |

### `nutrient_values`

| Column | Type | Notes |
|---|---|---|
| `id` | INTEGER PK | |
| `observation_id` | INTEGER FK → observations | |
| `nutrient` | TEXT | `energy_kj`, `energy_kcal`, `fat`, `saturated_fat`, `trans_fat`, `carbohydrates`, `sugars`, `added_sugars`, `fibre`, `protein`, `salt`, `sodium` |
| `value` | REAL | As read |
| `unit` | TEXT | `kJ`, `kcal`, `g`, `mg` |
| `per` | TEXT | `100g`, `100ml`, `serving` |
| `source` | TEXT | Same values as `observations.source` |
| `verified` | INTEGER | 1 if the user confirmed it |
| `confidence` | REAL NULL | 0–1, from extraction (Milestone 3) |

Unique on (`observation_id`, `nutrient`, `per`).

### `score_results`

| Column | Type | Notes |
|---|---|---|
| `id` | INTEGER PK | |
| `observation_id` | INTEGER FK → observations | |
| `algorithm_version` | TEXT | e.g. `ns2023-app0.1` |
| `scoring_category` | TEXT | |
| `status` | TEXT | `graded`, `range`, `insufficientData`, `notApplicable` |
| `grade` / `grade_min` / `grade_max` | TEXT NULL | `a`–`e` |
| `score` | INTEGER NULL | Nutri-Score points |
| `confidence` | TEXT | `high`, `medium`, `low` |
| `result_json` | TEXT | Full output: components, flags, notes |
| `computed_at` | TEXT | |

### `scans`

History of what the user looked at.

| Column | Type | Notes |
|---|---|---|
| `id` | INTEGER PK | |
| `product_id` | INTEGER FK → products | |
| `observation_id` | INTEGER FK → observations | The data shown at that time |
| `scanned_at` | TEXT | |

### `label_corrections`

What a label reader read vs what the user confirmed. One row per field that differed. This is how extraction accuracy is measured, and the raw material for improving it later. **Stored on the device only; never uploaded.**

| Column | Type | Notes |
|---|---|---|
| `id` | INTEGER PK | |
| `observation_id` | INTEGER FK → observations | The confirmed observation |
| `extractor` | TEXT | `ocr_local` or `ocr_vision` |
| `field` | TEXT | A label field (`sugars`, `salt_or_sodium`, …), `serving_size` or `per` |
| `extracted` | TEXT NULL | Value and unit as read, e.g. `52 g`. NULL if the reader missed the field |
| `corrected` | TEXT NULL | Value and unit as confirmed. NULL if the user removed it |
| `confidence` | REAL NULL | The reader's confidence in its reading |
| `created_at` | TEXT | |

## Migrations

`PRAGMA user_version` holds the schema version. Each version has one migration function. Migrations only add; they never drop user data.

## Planned (Milestone 4+)

`ingredients`, `ingredient_synonyms`, `additives`, `observation_ingredients` — filled from Open Food Facts taxonomies.
