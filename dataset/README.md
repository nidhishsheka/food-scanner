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
