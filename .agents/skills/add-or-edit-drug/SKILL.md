---
name: add-or-edit-drug
description: >-
  Guides adding or editing drug records in ValenceDrugDataList (PK parameters,
  routes, bioavailability, half-life/k_clear sync, vd_basis, salt/prodrug
  equivalence_factor, active_metabolite, dosage_tiers scope, ddi_class, and
  valence_library.json manifest counts). Use whenever adding a new substance or
  modifying any JSON record under assets/data/*.json or assets/data/journal/*.json.
---

# Add or Edit Drug Records (`ValenceDrugDataList`)

Follow this runbook whenever adding a new drug or editing an existing record in
`assets/data/hrtDrugs.json`, `assets/data/general/*.json`, or
`assets/data/journal/*.json`.

## Pre-checks

1. Read `../ValenceClient/spec/30-dataset-and-ddi.md` (§30.2–§30.6, §30.10–§30.14)
   and `.agents/rules/dataset-ddi-inserts.md`.
2. Confirm the substance is **not** a banned research chemical (RC) or designer
   substance (never re-introduce `black_zone.json` or RC entries).
3. If introducing any new JSON key or enum value, **stop and update
   `../ValenceClient/spec/30-dataset-and-ddi.md` first**, then implement strict
   parsing in `../ValencePKPD`.

## Step-by-Step Procedure

1. **Locate the target dataset shard** (check `valence_library.json` for all 7
   shards) and verify `drug_id` is globally unique across all 7 files.
2. **Verify routes & bioavailability (`routes`, `parameters.bioavailability`, `route_params`)**:
   - Match real human clinical routes (never leave template `"oral"` / `F=0.75`
     on IV/IM/SC-only anesthetics, peptides, or local infiltration agents).
   - For IV bolus routes, set `bioavailability: 1.0`, `ka: 60.0`, and
     `route_params.intravenous.iv_bolus: 1`.
   - For `dose_unit == "IU"`, declare `parameters.iu_potency_mg_per_iu` (`> 0`).
3. **Sync `half_life` and `k_clear`**:
   - Compute `k_clear = round(ln(2) / half_life, 6)`.
   - Sync `half_life` and `k_clear` inside `route_params.*` unless the route is
     an explicit absorption-limited flip-flop exception (e.g., transdermal patch
     or rectal progesterone).
   - For fast-hydrolyzed prodrugs (e.g., fosphenytoin), record the **active
     moiety's** elimination half-life and Vd, encoding conversion speed in `ka`.
4. **Verify `vd_basis`, salt equivalence, and stoichiometry (§30.14)**:
   - Oral apparent volume ($V_z/F$, $V_{ss}/F$) MUST set `"vd_basis": "VdF"`
     (or `"Vd/F"`); true IV volume uses `"V1"` / `"Vss"` / `"Vz"`; unverified
     basis uses `"unknown"`.
   - Salt/ester/prodrug records weighed by salt mass MUST set
     `parameters.equivalence_factor` (and `parameters.molar_stoichiometry` when
     1 mol dissociates into >1 active ion, e.g., $\text{Li}_2\text{CO}_3 \to 2.0$).
   - Duplicate brand/salt records using `alias_of` MUST keep their own accurate
     `molecular_weight` and `parameters.equivalence_factor`.
5. **Configure `active_metabolite` (§30.11) & `ddi_washout_h` (§30.10)** when
   clinically relevant:
   - High first-pass oral conversion drugs set `"presystemic": true` and
     `"oral_absorption_frac"`.
   - Set `"active_moiety_sum": true` only when clinical TDM measures the
     parent + metabolite sum (e.g., fluoxetine, venlafaxine, bupropion,
     risperidone, TCAs); set `false` for parent-only TDM or prodrugs (clozapine,
     carbamazepine, codeine, tramadol, DXM, diazepam).
   - Irreversible enzyme inhibitors and vesicular depleters (irreversible MAOIs,
     disulfiram, furazolidone, reserpine, safinamide) MUST set `ddi_washout_h`
     (typically `336.0`).
6. **Verify `dosage_tiers` and curated fallback parity (§30.5)**:
   - Check unit parity across `dose_unit`, `routes[].unit`, and
     `dosage_tiers.unit`.
   - Explicitly declare `"scope": "single"` on multi-day/multi-week depot
     injection or pellet routes, and `"scope": "daily"` on daily oral routes.
   - If the record has no tiers, declare `tiers_not_applicable` or
     `tiers_status: "no_verifiable_data"` plus a non-empty `tiers_note`.
   - If editing `dosage_tiers` for any of the 75 curated IDs in
     `../ValenceClient/test/contract/curated_tiers_drift_test.dart`, mirror the
     exact values into `../ValencePKPD/lib/src/pd/dosage_tiers.dart`
     (`_kCuratedDosageTiers`).
7. **Assign DDI class (`ddi_class` / `ddi_class_status` / `secondary_ddi_classes`)**:
   - Every record MUST have either a valid `ddi_class` or
     `ddi_class_status: "none_confirmed"` (mutually exclusive).
   - Add `secondary_ddi_classes` for independent high-risk mechanisms
     (`cyp_inhibitor`, `qt_prolonging`, `enzyme_inducing_anticonvulsant`,
     `serotonergic_opioid`, etc.) without duplicating `ddi_class`.
8. **Sync `estimated_params` (§30.13)**:
   - Record per-parameter provenance in `estimated_params`
     (`ka`, `bioavailability`, `volume_of_distribution`, `half_life`); keep
     `estimated_pk: true` if any parameter is estimated (required when `ka == 1.4`).
9. **Sync manifest counts**:
   - If adding/removing substances, update each dataset's `count` and top-level
     `substance_count` in `valence_library.json`, plus `README.md` and
     `../ValenceClient` READMEs & `spec/30`.

## Validation

1. Run the verification helper script from the `ValenceDrugDataList` repo root:
   ```bash
   python3 .agents/skills/add-or-edit-drug/scripts/verify_drug.py
   # Or target specific drug IDs:
   python3 .agents/skills/add-or-edit-drug/scripts/verify_drug.py journal_lithium journal_bupropion
   ```
2. Run the dataset integrity suite:
   ```bash
   flutter analyze && flutter test
   ```
3. Run cross-package strict parsing & drift checks from `../ValenceClient` using
   temporary gitignored `pubspec_overrides.yaml` (see the `cross-repo-release`
   skill), then remove `pubspec_overrides.yaml`.
