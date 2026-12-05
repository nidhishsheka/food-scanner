# Database schema

> Milestone 1. To be written.

Will cover:
- `products` — identity (barcode, name, brand, category)
- `observations` — one per scan or import, dated, with source; never overwritten
- `nutrient_values` — per observation, original value + unit + basis + source + confidence
- `ingredients`, `additives`, `product_ingredients`
- `score_results` — grade, range, contributions, algorithm version
- Indexes, migrations, and what is cached vs authoritative
