# data/

Local storage (SQLite). Schema defined in `docs/DATABASE_SCHEMA.md`.

- Products, dated observations, nutrient values with provenance, score results with algorithm version
- Scan history and offline cache

Original values are stored as read. Calculated values are never stored in place of them.
