# Comparison and alternatives

**Status:** v0.1, implemented in `lib/compare/compare.dart`, `lib/app/alternatives_service.dart` (Milestone 5).

## Side by side

Two products, per 100 g (or 100 ml when both are drinks), from the values the app already has.

| Nutrient | Better |
|---|---|
| Energy, sugars, added sugars, saturated fat, trans fat, sodium | Less |
| Fibre, protein | More |

- **About the same:** the difference is within 5 % of the larger value, or within 5 kcal / 10 mg sodium / 0.2 g, whichever is larger.
- **Unknown:** one product doesn't declare it, or the value failed validation.
- **Overall:** the better grade wins; with equal grades, fewer Nutri-Score points. If either product has a grade range or no grade, there is no overall winner.
- **Warnings:** different scoring categories (e.g. a drink vs a snack), or per 100 g vs per 100 ml.

## Better options

1. **Category:** the product's most specific Open Food Facts category (`categories_tags` run from general to specific, so the last one). Products without a category only compare against the user's own scans of the same scoring category.
2. **Candidates:**
   - products the user has scanned in the same category;
   - Open Food Facts API v2 search: `categories_tags=<category>`, `countries_tags=en:india`, `sort_by=nutriscore_score` (best first), 24 results.
3. **Grading:** every candidate is graded by this app (SCORING_SPEC.md), never by Open Food Facts' own score, so all grades are comparable.
4. **Kept:** a better grade than the current product, or the same grade with fewer points. If the current product has no single grade, all graded candidates are kept.
5. **Order:** grade, then points. At most 5.
6. **Coverage is always stated:** "Graded by this app among N … products". Open Food Facts doesn't list every product, so "no better option" means none among those checked.

The search runs only when the user taps "Find better options".

## Sharing with Open Food Facts

Only labels the user entered or checked (not data downloaded from Open Food Facts), and only with a barcode.

- The screen lists **exactly** the fields that will be sent (`contributionFields`, tested): name, brand, pack size, serving size, `nutrition_data_per`, each confirmed nutrient value and unit (no derived values), ingredients, `add_countries=India`, and app name/version.
- The user must tick a consent box and use **their own Open Food Facts account**. The password is used for that one request and never stored.
- Endpoint: `POST /cgi/product_jqm2.pl` (Open Food Facts write API v2).
- **Debug builds send to the test server** (`world.openfoodfacts.net`), so nothing real is published during development. Release builds send to `world.openfoodfacts.org`.
- Contributions are published under the Open Database License.
