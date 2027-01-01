---
name: edit-ddi-matrix
description: >-
  Guides adding, splitting, or updating DDI classes and interaction rules in
  ValenceDrugDataList (assets/data/ddi/base.json and journal.json) while
  preserving base/journal isolation, mechanism/dose_weighted invariants,
  4-locale copy hygiene, citation validity, and README/spec count parity. Use
  whenever editing DDI classes, rules, severities, or drug ddi_class mappings.
---

# Edit DDI Safety Matrix (`ValenceDrugDataList`)

Follow this runbook whenever adding, splitting, or modifying DDI classes or
interaction rules in `assets/data/ddi/base.json` and
`assets/data/ddi/journal.json`.

## Hard Invariants

1. **Contract first**: Adding, renaming, or removing a DDI class ID MUST update
   the class table in `../ValenceClient/spec/30-dataset-and-ddi.md` (§30.6) so
   `readme_numbers_contract_test.dart` stays green.
2. **`base.json` self-containment**: Every rule in `base.json` MUST reference
   classes defined in `base.json` ONLY. Any rule where either `a` or `b` is a
   journal-only class belongs in `journal.json`.
3. **No blind template cloning**: Never split a DDI class by mechanically
   copying rules and swapping class IDs. Verify pharmacology, mechanism,
   severity, and clinical citations for every pair individually.
4. **`dose_weighted: true` strictly gated (§30.8)**: Only rules with
   `"mechanism": "cns_sedation"` may set `"dose_weighted": true`. Every other
   mechanism MUST set `"dose_weighted": false`.
5. **Four-locale user-facing copy**: All four keys (`zh_cn`, `zh_tw`, `en`,
   `ja`) must be non-empty, pharmacologically consistent with `mechanism`, and
   completely free of internal audit notes (never leave `第四轮`, `Round-4`,
   `第4ラウンド`, etc.).
6. **Citation hygiene (§30.7)**:
   - Every rule MUST carry non-empty `sources[]` and `reviewed_at` (`YYYY-MM`).
   - Citations must genuinely support that specific pair (never paste `Xyrem`
     onto non-GHB rules, `cocaethylene` onto non-stimulant rules, or `Adderall`
     onto unrelated classes).
   - Never mix an unrelated FDA/literature citation into an `UNVERIFIED:` rule
     to bypass the engine's `unverifiedOnly` downgrade gate.

## Step-by-Step Procedure

1. Decide whether the class or pair belongs in `base.json` (both classes in
   `base.json`) or `journal.json` (either class in `journal_only_classes`).
2. Ensure no duplicate unordered `(a, b)` pair exists across `base.json` and
   `journal.json`.
3. For individual high-risk drugs inside a broader low-risk class (e.g., strong
   CYP1A2/2D6/3A4 inhibitors, Known-Risk TdP drugs, serotonergic opioids), mount
   a dedicated class or `secondary_ddi_classes` on the drug record rather than
   inflating or silencing an entire class.
4. Run the DDI audit & count reporter script:
   ```bash
   python3 .agents/skills/edit-ddi-matrix/scripts/audit_ddi.py
   ```
5. Sync the exact counts printed by `audit_ddi.py` into all four docs:
   - `ValenceDrugDataList/README.md`
   - `../ValenceClient/spec/30-dataset-and-ddi.md` (§30.6 & §30.7)
   - `../ValenceClient/README.md`
   - `../ValenceClient/README.zh-CN.md`
6. Run `flutter analyze && flutter test` in `ValenceDrugDataList`, and verify
   `test/contract/dataset_engine_contract_test.dart` +
   `test/contract/readme_numbers_contract_test.dart` in `../ValenceClient`.
