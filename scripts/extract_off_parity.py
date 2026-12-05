#!/usr/bin/env python3
"""Extract Nutri-Score 2023 parity cases from an Open Food Facts server checkout.

Usage:
  git clone --depth 1 --filter=blob:none --sparse \
      https://github.com/openfoodfacts/openfoodfacts-server.git off
  (cd off && git sparse-checkout set tests/unit)
  python3 scripts/extract_off_parity.py off > test/fixtures/off_nutriscore_2023_parity.json

Each case holds the per-100 g/ml inputs OFF used and the score, grade and
per-component points OFF computed. Our scorer must reproduce them exactly.
"""
import glob
import json
import os
import subprocess
import sys

off_dir = sys.argv[1]
results_dir = os.path.join(off_dir, 'tests/unit/expected_test_results/nutriscore')
commit = subprocess.run(['git', '-C', off_dir, 'rev-parse', 'HEAD'],
                        capture_output=True, text=True).stdout.strip()


def nutrient(agg, key):
    n = agg.get(key)
    return None if n is None else n.get('value')


cases = []
for path in sorted(glob.glob(os.path.join(results_dir, '*.json'))):
    product = json.load(open(path))
    ns = product.get('nutriscore', {}).get('2023')
    if not ns or not ns.get('nutriscore_computed'):
        continue
    data = ns['data']
    agg = product.get('nutrition', {}).get('aggregated_set', {}).get('nutrients', {})
    components = {c['id']: c for side in ('negative', 'positive')
                  for c in data['components'][side]}

    fvl = components.get('fruits_vegetables_legumes', {}).get('value')
    nns = components.get('non_nutritive_sweeteners', {}).get('value')

    cases.append({
        'name': os.path.basename(path)[:-5],
        'category': {
            'beverage': bool(data.get('is_beverage')),
            'water': bool(data.get('is_water')),
            'cheese': bool(data.get('is_cheese')),
            'fat_oil_nuts_seeds': bool(data.get('is_fat_oil_nuts_seeds')),
            'red_meat': bool(data.get('is_red_meat_product')),
        },
        'input': {
            'energy_kj': nutrient(agg, 'energy'),
            'fat_g': nutrient(agg, 'fat'),
            'saturated_fat_g': nutrient(agg, 'saturated-fat'),
            'carbohydrates_g': nutrient(agg, 'carbohydrates'),
            'sugars_g': nutrient(agg, 'sugars'),
            'salt_g': nutrient(agg, 'salt'),
            'fiber_g': nutrient(agg, 'fiber'),
            'proteins_g': nutrient(agg, 'proteins'),
            'fruits_vegetables_legumes_percent': fvl,
            'non_nutritive_sweeteners': nns,
        },
        'expected': {
            'score': ns['score'],
            'grade': ns['grade'],
            'count_proteins': bool(data.get('count_proteins')),
            'points': {cid: c['points'] for cid, c in components.items()},
        },
    })

json.dump({
    'source': 'openfoodfacts/openfoodfacts-server tests/unit/expected_test_results/nutriscore',
    'commit': commit,
    'cases': cases,
}, sys.stdout, indent=2)
print()
