# ingredients/

**Pure Dart. No Flutter imports.**

- `ingredient_parser.dart` — ingredient list → tree (percentages, nested brackets, additive codes, section headings)
- `additives.dart` + `additive_data.g.dart` — 724 E/INS codes from the Open Food Facts taxonomy (ODbL). Regenerate with `scripts/generate_additives.py`; don't edit the `.g.dart` by hand
- `allergens.dart` — FSSAI allergen list + sesame, mustard; keyword detection with exceptions; "Contains" / "May contain" statements
- `analysis.dart` — everything an ingredient list tells us: additives with their label class, allergens, traces, sugar names, palm oil, hydrogenated fat, first ingredient
