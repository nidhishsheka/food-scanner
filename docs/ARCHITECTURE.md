# Architecture

> Milestone 1. To be written.

Will cover:
- Rule #1: everything shown to the user is traceable to data, a calculation or evidence
- Module boundaries (`acquisition`, `nutrition`, `ingredients`, `compare`, `data`, `ui`) and what each may import
- Data flow: scan → identify → fetch or extract → verify → normalise → validate → score → explain → display
- The label-extractor interface (local OCR, vision model and manual entry behind one contract)
- Offline behaviour and caching
- Technology choices (see DECISIONS.md 001–002)
