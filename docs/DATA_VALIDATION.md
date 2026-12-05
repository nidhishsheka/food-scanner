# Data validation

**Status:** v0.1, implemented in `lib/nutrition/normalize.dart` and `lib/nutrition/validation.dart` (Milestone 2)

Every nutrition value passes through the same pipeline, whatever its source:

```
raw values (any unit, any basis)  →  normalise  →  validate  →  score
```

Originals are always kept. Normalised values record what they were derived from.

---

## 1. Canonical form

| Nutrient | Canonical unit |
|---|---|
| Energy | kJ and kcal (both kept) |
| Fat, saturated fat, trans fat, carbohydrate, sugars, added sugars, fibre, protein, salt | g |
| Sodium | mg |

Basis: **per 100 g** for solids, **per 100 ml** for liquids.

## 2. Unit conversions

| From | To | Rule |
|---|---|---|
| kcal | kJ | × 4.184 |
| kJ | kcal | ÷ 4.184 |
| mg | g | ÷ 1000 |
| µg | g | ÷ 1 000 000 |
| sodium (g) | salt (g) | × 2.5 |
| salt (g) | sodium (mg) | × 400 |

- When both kJ and kcal are declared, both are kept as declared. The scorer uses kJ.
- When both salt and sodium are declared, both are kept. The scorer uses salt. A mismatch of more than 10 % between them is a warning.
- Derived values are rounded to 4 decimal places to remove floating-point noise (so 0.08 g sodium becomes exactly 0.2 g salt).

## 3. Per serving → per 100

```
value per 100 = value per serving × 100 ÷ serving size
```

- Needs a serving size in g (or ml). Without one, per-serving values can't be used and are reported as missing.
- ml is treated as g (density 1) only when the label gives no other information. This is flagged.
- Per-serving values are always **shown** alongside per-100 values when a serving size is known (`perServing()`), but scoring always uses per 100.

## 4. Checks

Each check produces an issue with a severity.

### Errors — the value can't be right

| Code | Rule |
|---|---|
| `negative_value` | Any value < 0 |
| `over_100g` | Any g-nutrient > 100 g per 100 g |
| `energy_impossible` | Energy > 3800 kJ (≈ 908 kcal) per 100 g. Pure fat is ≈ 3700 kJ |
| `sugars_exceed_carbs` | Sugars > carbohydrate + 0.5 g |
| `added_exceed_total_sugars` | Added sugars > sugars + 0.5 g |
| `saturated_exceed_fat` | Saturated fat > fat + 0.5 g |
| `macros_exceed_100` | Fat + carbohydrate + protein > 105 g per 100 g |

The 0.5 g margin absorbs label rounding.

**An error on a value makes that value unusable.** If it's a required scoring input, the grade becomes a range (SCORING_SPEC.md §6). For label scans the user is asked to fix it.

### Warnings — suspicious, but can be legitimate

| Code | Rule |
|---|---|
| `energy_mismatch` | Declared energy differs from calculated energy by more than max(15 %, 20 kcal) |
| `salt_sodium_mismatch` | Declared salt and sodium disagree by more than 10 % |
| `trans_plus_saturated_exceed_fat` | Trans fat + saturated fat > fat + 0.5 g |
| `ml_assumed_as_g` | Per-serving values in ml converted assuming density 1 |

Warnings never remove values. They lower confidence and are shown in the product details.

## 5. Energy cross-check

```
calculated kcal = 4 × protein + 4 × carbohydrate + 9 × fat
```

It's an **anomaly detector, not proof**. Legitimate differences come from:

- fibre (≈ 2 kcal/g; labels differ on whether carbohydrate includes it)
- polyols / sugar alcohols (≈ 2.4 kcal/g)
- organic acids (≈ 3 kcal/g) and alcohol (7 kcal/g)
- label rounding

That's why the tolerance is wide (15 % or 20 kcal, whichever is larger) and why a mismatch is only a warning. The check runs only when energy, protein, carbohydrate and fat are all present.

## 6. Confidence

Confidence describes the data, never the product. It is computed from the scoring inputs:

| Level | When |
|---|---|
| **Low** | Any required scoring input missing or invalid (the grade is then a range or "not enough data"), or any required input comes from unverified label extraction (Milestone 3) |
| **Medium** | Any warning; or fibre not declared; or category assumed (product had no category) |
| **High** | Everything else |

Each value also carries its source: `off`, `manual`, `ocr_local`, `ocr_vision`, plus whether the user verified it. The app always shows where the data came from.

## 7. Open Food Facts data

- Read from the API v2 `nutriments` object, `_100g` fields.
- `energy-kj_100g` is used for kJ when present, then `energy_100g` (which OFF stores in kJ).
- `sodium_100g` is in **g** on OFF; it is converted to mg.
- If `nutrition_data_per` is `serving` and only `_serving` values exist, §3 applies using `serving_quantity`.
- OFF's own Nutri-Score is not used for display; it is only used in tests.
