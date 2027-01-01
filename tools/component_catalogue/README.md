# EloRack Offline Hardware Component Catalogue Pipeline

Reproducible development-time ingestion pipeline producing the bundled offline component identity catalogue shipped with EloRack (`assets/catalogue/component_catalogue.json`).

## Sources

- **KiCad Official Symbol Libraries (`8.0.8` pinned ref)**: licensed under `CC-BY-SA-4.0 WITH KiCad-libraries-exception` (https://www.kicad.org/libraries/license/).
- **EloRack Curated Maker Hardware**: common maker boards and passive families ensuring exact module names link cleanly to local EloRack studio illustrations.

## Rebuild

```bash
python3 tools/component_catalogue/build_catalogue.py
```

Raw downloaded `.kicad_sym` files are cached under `tools/component_catalogue/cache/` (never bundled into the mobile app). Quality statistics are written to `tools/component_catalogue/reports/quality_report.json`.
