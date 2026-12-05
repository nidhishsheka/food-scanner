# Test fixtures

| File | Source |
|---|---|
| `off_nutriscore_2023_parity.json` | Inputs and expected Nutri-Score 2023 results extracted from Open Food Facts' own test suite (`tests/unit/expected_test_results/nutriscore/`, commit recorded in the file). Regenerate with `scripts/extract_off_parity.py`. |
| `off_v2_product_found.json` | Trimmed API v2 response from Open Food Facts' integration tests (`get-existing-product.json`). Note: this test product declares more sugar than carbohydrate, which our validator correctly flags. |
| `off_v2_product_not_found.json` | API v2 "product not found" response from the same suite. |

Open Food Facts server: https://github.com/openfoodfacts/openfoodfacts-server. These files contain numeric data only; no Open Food Facts code is included in this project.
