# Label check

Version `audit-1.0`. Code: `lib/audit/`. Decision 020.

The result screen's **Label check** answers two questions: do the label's numbers agree with each other, and do the claims printed on the pack meet the FSSAI conditions for them? It flags things to check on the pack. A flag can come from label rounding, a printing error or a reading mistake; it is never presented as proof that the maker did anything wrong.

## 1. Consistency

These are the validation checks in DATA_VALIDATION.md §4, shown in plain words:

| Check | Flag |
|---|---|
| Energy vs 4 × protein + 4 × carbohydrate + 9 × fat | "Energy doesn't add up" (beyond max(15 %, 20 kcal); DATA_VALIDATION.md §5 explains the tolerance) |
| Salt vs sodium × 2.5, when both are printed | "Salt and sodium don't match" (beyond 10 %) |
| Sugars ≤ carbohydrate; added ≤ total sugars; saturated ≤ fat; saturated + trans ≤ fat | "More sugar than carbohydrate", etc. |
| Fat + carbohydrate + protein ≤ 105 g; no value over 100 g; energy ≤ 3800 kJ; no negatives | "Nutrients add up to more than 100 g", etc. |

When nothing is flagged, it says "The label adds up" and how many checks ran.

## 2. Claims

Claims come from Open Food Facts labels (`labels_tags`) or from the front-of-pack photo (recognised text, matched against common wordings in `lib/audit/claims.dart`; the user can remove a wrongly detected claim). Each is checked against FSSAI Advertising and Claims Regulations 2018, Schedule I. Solids per 100 g, liquids per 100 ml:

| Claim | Condition |
|---|---|
| Sugar free | Sugars ≤ 0.5 g |
| Low sugar | Sugars ≤ 5 g (solids) / 2.5 g (liquids) |
| Fat free | Fat ≤ 0.5 g |
| Low fat | Fat ≤ 3 g / 1.5 g |
| Saturated fat free | Saturated fat ≤ 0.1 g |
| Low saturated fat | Saturated fat ≤ 1.5 g / 0.75 g |
| Trans fat free | Trans fat < 0.2 g (< 1 g for edible oils and fats) |
| Sodium / salt free | Sodium ≤ 5 mg |
| Very low sodium | Sodium ≤ 40 mg |
| Low sodium / salt | Sodium ≤ 120 mg |
| Low calorie | Energy ≤ 40 kcal / 20 kcal |
| Source of protein | Protein ≥ 5 g / 2.5 g, or ≥ 2.5 g per 100 kcal |
| High protein | Protein ≥ 10 g / 5 g, or ≥ 5 g per 100 kcal |
| Source of fibre | Fibre ≥ 3 g / 1.5 g, or ≥ 1.5 g per 100 kcal |
| High fibre | Fibre ≥ 6 g / 3 g, or ≥ 3 g per 100 kcal |
| No added sugar | No sugar-type ingredient (sugar, jaggery, honey, syrups, dextrose…), and added sugars not declared above 0.5 g (regulation 6, non-addition claims) |

Protein thresholds are 10 % / 20 % of the protein RDA per 100 g (5 % / 10 % per 100 ml or per 100 kcal), taking the RDA as 50 g, the same basis as the insights. Where FSSAI allows a per-100-kcal alternative, a claim fails only if it fails every option.

A claim whose nutrient isn't on the label is shown as "can't check", not as a flag.

## 3. Not checked (yet)

- Per-serving column vs per-100 column (the reader keeps one column).
- Allergen statement vs ingredients.
- Veg/non-veg mark vs ingredients.
- Comparative claims ("30 % less sugar"), which need the reference product.
- Health claims and other wording rules in the regulations.

## 4. As a misread detector

On the label check screen the same consistency checks catch reading mistakes before saving. The benchmark measures how many misread labels they catch and how often they flag correct ones (`scripts/evaluate_benchmark.dart`, "Label check as a misread detector").

## Additional context in 1.0

A no-refined-sugar claim is distinct from no-added-sugar. The latter checks declared added sugar above zero and ingredient evidence. Maltodextrin or malt extract alone leaves the claim unresolved. Ingredient presence checks quote top-level declarations. Comparative, broad health, cholesterol and research claims request additional evidence. Sweetener sums refer only to explicitly quantified top-level ingredient weights. They do not measure sugar grams. Flags are screening results subject to manual review.
