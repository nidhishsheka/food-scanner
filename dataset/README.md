# Real-product test dataset

The ground truth for the whole project. OCR accuracy, scoring regressions and validation rules are all measured against it.

**Target:** 50–100 Indian packaged products. Aim for variety, not volume.

## What to collect

Spread across categories, roughly:

| Category | How many |
|---|---|
| Chips and namkeen | 8–10 |
| Biscuits and cookies | 8–10 |
| Instant noodles and pasta | 5–8 |
| Breakfast cereals, muesli, oats | 6–8 |
| Soft drinks, juices, energy drinks | 6–8 |
| Dairy: milk, curd, flavoured milk, paneer, cheese | 6–8 |
| Chocolate and sweets | 5–6 |
| Protein bars and "health" snacks | 5–6 |
| Oils, ghee, butter, spreads | 4–5 |
| Sauces, ketchup, ready-to-eat | 4–5 |

Include some awkward cases on purpose: curved packets, shiny wrappers, tiny print, per-serve-only tables, Hindi or regional-language labels, and products with front claims like "high protein" or "no added sugar".

## Photos (per product)

Name files `<id>_<side>.jpg`, e.g. `012_nutrition.jpg`.

| Side | Notes |
|---|---|
| `front` | Whole front, including claims |
| `back` | Whole back |
| `nutrition` | Nutrition table, flat and in focus. Take a second, worse photo too (angle, glare) — real users won't be careful. |
| `ingredients` | Full ingredient list |
| `barcode` | Barcode, readable |

Photos go in `photos/`. Keep originals; don't crop or edit them.

## Entering values

One row per product in `test_dataset.csv`. Copy values **exactly as printed**, then convert:

- `basis`: `per_100g` or `per_100ml` — whichever the label uses. If the label only gives per serving, put per-serving values in `notes` and calculate per 100 in the columns.
- `sodium_mg`: if the label gives salt instead, write salt in `notes` and sodium = salt (g) × 400.
- Leave a cell **empty** when the label doesn't give it. Never write 0 for "not stated".
- `ingredients_text`: copy exactly, including INS numbers and brackets. Wrap in double quotes.
- `front_claims`: claims on the pack separated by `;`, e.g. `high protein;no added sugar`.
- `veg_mark`: `veg`, `non_veg` or empty.
- `in_off`: after collecting, look up the barcode on Open Food Facts: `yes_complete`, `yes_partial` or `no`.
- `collected_on`: `YYYY-MM-DD`.

Ask a second person to double-check 10 random rows against the photos. Mistakes here become mistakes in every test.

## Recognised text (for measuring the label reader)

For each product, on an Android phone or iPhone:

1. In the app, look up any barcode that isn't in Open Food Facts (or use **No barcode? Add a label**) → **Take a photo of the label** (or **Choose a photo** to use the `nutrition` photo you already took).
2. On the check screen, open **What the reader saw** → **Copy as JSON for the test dataset**.
3. Paste it into `ocr/<id>.json` (e.g. `ocr/012.json`). You don't need to save the product in the app.

Do this for the good photo. For the deliberately bad photo, save it as `ocr/<id>_bad.json` and add a second CSV row with id `<id>_bad` and the same values.

## Measuring

```bash
dart run scripts/evaluate_label_reader.dart
```

It prints, per nutrient: how many true values the reader got right (recall), how many of its readings were right (precision), its average confidence when right vs wrong, and every mistake. Products without an `ocr/` file are skipped.

The confidence columns decide the highlighting threshold on the check screen (currently 0.8): values the reader gets wrong should sit below it.
