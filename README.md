# ValenceDrugDataList

Standardized pharmacological drug library and drug–drug interaction (DDI) datasets for **The Valence Project**.

## Importing in ValenceClient

ValenceClient ships with an empty drug library by default. You can add this repository directly as a drug library in two ways:

1. **Repository URL**: In ValenceClient → *Drug Libraries*, enter:
   ```
   https://github.com/Mizauka/ValenceDrugDataList
   ```
   (or shorthand `Mizauka/ValenceDrugDataList`, or a branch URL `https://github.com/Mizauka/ValenceDrugDataList/tree/<branch>`).
2. **ZIP Archive**: Download this repository as a `.zip` archive (e.g. GitHub *Code → Download ZIP*) and select it in ValenceClient → *Drug Libraries → Import ZIP / JSON*.

## Standard Library Manifest (`valence_library.json`)

Every standard Valence Drug Library repository contains a root [`valence_library.json`](valence_library.json) manifest (`schema_version: 1`) declaring:

- `id`, `name`, `version`, `description`, `author`, `homepage`, `license`
- `datasets[]`: relative paths to drug array JSON files with `id`, `name`, optional `name_i18n`, `kind`, `journal_group`, and `default_enabled`
- `ddi[]`: relative paths to DDI rule JSON files
- `inserts[]`: relative paths to package insert / monograph shard JSON files

## Datasets (`assets/data/`)

Research chemicals (RCs) and experimental designer substances are excluded. This catalog retains clinical medications, common everyday substances, HRT/endocrine drugs, psychiatric prescriptions, and Class I / II scheduled medications (**588 substances** in total; per-dataset counts are also declared as `count` / `substance_count` in `valence_library.json`):

- **HRT & Endocrine**: `assets/data/hrtDrugs.json` (18)
- **General Medical**:
  - `assets/data/general/general_otc_supplements.json` (43)
  - `assets/data/general/general_prescription.json` (134)
- **Psychiatric & Scheduled**:
  - `assets/data/journal/common_psychoactive.json` (17)
  - `assets/data/journal/prescription_psychiatric.json` (195)
  - `assets/data/journal/china_class2.json` (99)
  - `assets/data/journal/china_class1.json` (82)
- **DDI Safety Matrix** (50 classes, 445 rules; 295 active alerts, plus 150
  lookup-only rules — 144 `lowRisk` and 16 solely-`UNVERIFIED`-sourced, 10 of
  which are also `lowRisk`):
  - `assets/data/ddi/base.json` (37 classes, 263 rules)
  - `assets/data/ddi/journal.json` (13 journal-only classes, 182 rules)
- **Package Inserts**: `assets/data/inserts/*.json`

## DDI class assignment semantics

Each drug carries at most one `ddi_class`. Three states are distinguished:

- `ddi_class: "<class>"` — assigned to that interaction class.
- `ddi_class_status: "none_confirmed"` (and no `ddi_class`) — manually reviewed
  and confirmed to belong to **none of the classes defined in this library**.
  This does not mean the drug has no interactions at all.
- Neither field — **not yet reviewed**; absence must never be read as
  "confirmed no class".

A drug may additionally carry `secondary_ddi_classes: [...]` for a second,
independent interaction mechanism (e.g. St John's wort is primarily
`serotonergic_supplement` for serotonergic risk and secondarily an enzyme
inducer; phenobarbital is primarily an enzyme inducer and secondarily
`alcohol_ghb`). Pairing must consider primary ∪ secondary classes on both
sides and take the highest severity. The class id
`enzyme_inducing_anticonvulsant` is a legacy name retained for
compatibility: its label is now "Strong Enzyme Inducers (CYP/P-gp; legacy
id)" and it also covers non-anticonvulsant strong inducers such as rifampin
and efavirenz (St John's wort carries it as a secondary class; moderate/
weak inducers such as topiramate and modafinil use
`enzyme_inducer_moderate`, the latter as a secondary class). `alias_of: "<drug_id>"` marks a same-substance
duplicate entry (brand/USAN/synonym) whose canonical entry is the target.

Entries without `dosage_tiers` must say why: `tiers_not_applicable` (dosing
basis incompatible with an mg ladder, e.g. `inhaled_mac`, `topical_local`,
`plant_variable`, `metabolite_no_dosing`) or
`tiers_status: "no_verifiable_data"` (reviewed, no verifiable human dosing
source), each with a `tiers_note`. Absence of tiers without either marker
means not yet reviewed and must not occur in this catalog.

Estrogens, lamotrigine, and valproate have dedicated classes (`estrogen`,
`lamotrigine`, `valproate`) split out of `hrt_endocrine` /
`mood_stabilizer_anticonvulsant`, so the estrogen–lamotrigine and
valproate–lamotrigine warnings fire only for those specific pairs instead of
any HRT × anticonvulsant or anticonvulsant × anticonvulsant combination. The
split-out classes carry copies of the parent classes' other rules to preserve
coverage.

## Licensing & Attribution

- **Package code (`lib/`, `test/`)**: licensed under the **MIT License** — see [`LICENSE`](LICENSE).
- **Upstream HRT PK references**: portions of the HRT pharmacokinetic parameter definitions are referenced from [Oyama's HRT Tracker](https://github.com/SmirnovaOyama/Oyama-s-HRT-Tracker) (Copyright (c) 2025 Joseph Smirnova Oyama), licensed under the **MIT License** (preserved in [`LICENSE`](LICENSE)).
- **Pharmacological & DDI datasets (`assets/data/`)**: licensed under **Creative Commons Attribution-ShareAlike 4.0 International (CC BY-SA 4.0)** — see [`LICENSE-DATA`](LICENSE-DATA). Includes curated open-access pharmacology references (PsychonautWiki, TripSit combination matrix, AGNP TDM consensus & published PK/PD literature).
