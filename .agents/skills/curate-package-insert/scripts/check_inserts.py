#!/usr/bin/env python3
"""Scan ValenceDrugDataList package inserts for homeopathic, veterinary, cosmetic, and route-mismatch SPL pollution."""
import json
import re
import sys
from pathlib import Path

REPO_ROOT = Path(__file__).resolve().parents[4]
MANIFEST_PATH = REPO_ROOT / "valence_library.json"

HARD_FORBIDDEN_RX = re.compile(
    r"\b(homeopathic|hpus|\bsuis\b|remedy makers|kavault|prascend|zoletil|"
    r"spf\s*\d+|sunscreen|antiperspirant|deodorant|hand sanitizer|lebody lab|"
    r"estradiol vaginal cream)\b",
    re.I,
)
VET_LABEL_RX = re.compile(
    r"\b(animal health|for veterinary use|veterinary product|for dogs|for cats|in horses|in swine|weaned pigs)\b",
    re.I,
)
TOPICAL_OR_EYE_RX = re.compile(
    r"\b(ophthalmic solution|instill\s+\w+\s+drop|eye drops|vaginal cream|"
    r"for external use only|apply a thin film|topical solution|scalp)\b",
    re.I,
)
LOCAL_ROUTES = {"topical", "ophthalmic", "transdermal", "gel", "patchapply", "patchremove"}
CONTENT_FIELDS = (
    "boxed_warning",
    "indications",
    "dosage_and_administration",
    "dosage_forms_and_strengths",
    "contraindications",
    "warnings",
    "adverse_reactions",
    "drug_interactions",
    "overdosage",
    "pharmacokinetics",
    "harm_reduction_notes",
)


def main() -> int:
    targets = set(sys.argv[1:])
    manifest = json.loads(MANIFEST_PATH.read_text(encoding="utf-8"))

    drugs_by_id: dict[str, dict] = {}
    for ds in manifest["datasets"]:
        for rec in json.loads((REPO_ROOT / ds["path"]).read_text(encoding="utf-8")):
            drugs_by_id[rec["drug_id"]] = rec

    errors: list[str] = []
    warnings: list[str] = []
    checked = 0

    for ins_rel in manifest["inserts"]:
        shard = json.loads((REPO_ROOT / ins_rel).read_text(encoding="utf-8"))
        for did, rec in shard.items():
            if targets and did not in targets:
                continue
            checked += 1
            if did not in drugs_by_id:
                errors.append(f"{ins_rel}: orphan insert '{did}' not in catalog")
                continue
            if not str(rec.get("source", "")).strip():
                errors.append(f"{ins_rel} [{did}]: missing source")
            if not any(str(rec.get(f, "")).strip() for f in CONTENT_FIELDS):
                errors.append(f"{ins_rel} [{did}]: empty stub insert")

            blob = json.dumps(rec, ensure_ascii=False)
            hard_hits = sorted({m.group(0).lower() for m in HARD_FORBIDDEN_RX.finditer(blob)})
            if hard_hits:
                errors.append(f"{ins_rel} [{did}]: forbidden SPL pattern(s): {hard_hits}")

            title_ind_dos = " ".join(
                str(rec.get(k, ""))[:300]
                for k in ("title", "indications", "dosage_and_administration")
            )
            vet_hits = sorted({m.group(0).lower() for m in VET_LABEL_RX.finditer(title_ind_dos)})
            if vet_hits:
                errors.append(f"{ins_rel} [{did}]: veterinary label pattern(s): {vet_hits}")

            routes = {str(r.get("route", "")).lower() for r in drugs_by_id[did].get("routes", [])}
            if not (routes & LOCAL_ROUTES):
                route_hits = sorted(
                    {m.group(0).lower() for m in TOPICAL_OR_EYE_RX.finditer(title_ind_dos)}
                )
                if route_hits:
                    warnings.append(
                        f"{ins_rel} [{did}] (routes={sorted(routes)}): possible local/ophthalmic mismatch {route_hits}"
                    )

    for w in warnings:
        print(f"[WARN] {w}")
    for e in errors:
        print(f"[FAIL] {e}")
    print(f"Scanned {checked} insert(s): {len(errors)} error(s), {len(warnings)} warning(s).")
    return 1 if errors else 0


if __name__ == "__main__":
    raise SystemExit(main())
