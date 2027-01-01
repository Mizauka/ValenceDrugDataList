---
name: curate-package-insert
description: >-
  Guides adding, updating, or auditing package insert entries in
  ValenceDrugDataList (assets/data/inserts/*.json) with strict anti-corruption
  screening against homeopathic, veterinary, cosmetic, sunscreen, and
  wrong-route DailyMed SPL pollution. Use whenever fetching or editing any
  package insert or monograph card.
---

# Curate Package Inserts (`ValenceDrugDataList`)

Follow this runbook whenever adding, replacing, or auditing entries under
`assets/data/inserts/*.json`.

## Five-Point Anti-Corruption Screen

Before writing any external label text (FDA DailyMed SPL, EMA SmPC, PMDA, or
monograph) into an insert shard, verify all five gates:

1. **Human clinical species**: Reject veterinary labels (`Prascend`, `Zoletil`,
   `Kavault`, `for dogs/cats/horses/swine/cattle`, `animal health`).
2. **Real pharmacopeial drug (never homeopathic or cosmetic)**: Reject
   homeopathic dilutions (`HPUS`, `homeopathic`, `suis`, `10X`/`30C`,
   `Remedy Makers`, sublingual drop remedies) and cosmetics/OTC toiletries
   (`SPF`, `sunscreen`, `deodorant`, `antiperspirant`, `hand sanitizer`,
   `face serum`, `moisturizer`, `scalp spray`).
3. **Route & systemic/local match**: Compare the candidate insert's dosage form
   against the drug record's `routes` in `assets/data/`. Never attach
   ophthalmic drops (`instill 1 drop in the eye`), topical ointments/creams,
   hemorrhoid sprays, or vaginal creams to a systemic oral or injectable entry.
4. **Monotherapy vs. combination framing**: If the catalog entry is a single
   ingredient (e.g., `journal_clavulanic_acid`, `journal_zolazepam`), never
   present a co-formulated partner's dosing (amoxicillin, tiletamine) as if it
   were monotherapy dosing; explicitly state the combination context.
5. **Authoritative monograph fallback**: When no clean human single-agent FDA
   SPL exists (e.g., herbal botanicals, dietary supplements, withdrawn or
   non-US medicines), write a concise curated monograph citing EMA HMPC, WHO,
   NIH ODS / LiverTox, Chinese Pharmacopoeia, or peer-reviewed clinical
   pharmacology rather than scraping a mismatched OTC SPL.

## Required Fields

Each entry under `assets/data/inserts/<shard>.json` is keyed by `drug_id` (must
exist in the catalog; no orphan keys) and must include:
- `source` (non-empty provenance label), `source_type` (`fda_spl_curated` /
  `ema_smpc` / `monograph`), and `title`.
- At least one non-empty clinical content field (`boxed_warning`,
  `indications`, `dosage_and_administration`, `contraindications`, `warnings`,
  `adverse_reactions`, `drug_interactions`, `overdosage`, `pharmacokinetics`,
  `harm_reduction_notes`).

## Validation

1. Run the insert anti-corruption scanner:
   ```bash
   python3 .agents/skills/curate-package-insert/scripts/check_inserts.py
   # Or inspect specific drug IDs:
   python3 .agents/skills/curate-package-insert/scripts/check_inserts.py hrt_e2 journal_kava
   ```
2. Run `flutter test` in `ValenceDrugDataList` to verify orphan-key and
   anti-corruption tests pass.
