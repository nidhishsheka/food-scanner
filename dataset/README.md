# Indian Packaged Food Benchmark (IPFB)

The ground truth for the whole project. OCR accuracy, grade agreement, the label check and Open Food Facts' data quality are all measured against it.

**Target:** IPFB-100 first (100 Indian packaged products), then scale up. Aim for variety, not volume.

## The quick way: benchmark mode in the app

1. In the app, **About → Help build the benchmark → Benchmark mode** on.
2. For each product: scan the barcode. On the result, tap **Benchmark: photograph this label** (or, if the product isn't found, **Add a label**). Take a photo of the nutrition table.
3. On the check screen, **check every value against the pack** and fix anything wrong. Your values are the truth for this product, so take care. Optionally tap **Read name, brand and claims from the front** for a front photo.
4. Save. The app keeps a record: your checked values, what the reader saw, the photos, the claims, and what Open Food Facts had for the barcode.
5. When you have a batch: **About → Export records and photos** and send them to your computer. Put the files in `dataset/ipfb/` (any sub-folder is fine).
6. Run:

```bash
dart run scripts/evaluate_benchmark.dart
```

It writes `dataset/REPORT.md`: how often each value is read right and by how much it's off, whether the reader's confidence means what it says, whether the grade from the read values matches the grade from the checked values, whether the label check catches misreads, and how often Open Food Facts agrees with the pack.

**Review.** Ask a second person to check 10 random records against their photos (`truth` in the JSON against `<id>_nutrition.jpg`). A wrong truth value becomes a wrong test.

**Photos and git.** The JSON records are small; commit them. Photos are a few MB each: commit them only if the repository uses Git LFS, or attach them to a GitHub release and keep the JSON in git.

**Record format** (`ipfb-1`): `lib/acquisition/benchmark.dart`. Values are per 100 g or 100 ml, energy in kcal, sodium in mg, using the column names below.

## The manual way: CSV

Use this for products you can't capture in the app, or to enter the second, deliberately bad photo of a label. Both kinds of data are evaluated together.

## What to collect

Spread across categories, roughly:

| Category | How many |
|---|---|
| Chips and namkeen | 12 |
| Biscuits and cookies | 12 |
| Instant noodles, pasta, ready-to-cook | 10 |
| Breakfast cereals, muesli, oats | 10 |
| Soft drinks, juices, energy drinks | 12 |
| Dairy: milk, curd, flavoured milk, paneer, cheese | 10 |
| Chocolate and sweets | 10 |
| Protein bars and "health" foods | 10 |
| Oils, ghee, butter, spreads | 6 |
| Sauces, ketchup, spreads, others | 8 |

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
dart run scripts/evaluate_benchmark.dart     # everything, writes REPORT.md
dart run scripts/evaluate_label_reader.dart  # CSV rows only, label reader only
```

The label-reader report prints, per nutrient: how many true values the reader got right (recall), how many of its readings were right (precision), its average confidence when right vs wrong, and every mistake. Products without an `ocr/` file are skipped.

The confidence columns decide the highlighting threshold on the check screen (currently 0.8): values the reader gets wrong should sit below it.
