#!/usr/bin/env python3
"""Audit base.json & journal.json DDI invariants and print exact doc sync counts."""
import json
import re
from pathlib import Path

REPO_ROOT = Path(__file__).resolve().parents[4]
BASE_PATH = REPO_ROOT / "assets/data/ddi/base.json"
JOUR_PATH = REPO_ROOT / "assets/data/ddi/journal.json"

VALID_SEVERITIES = {"danger", "unsafe", "caution", "synergy", "lowRisk"}
VALID_MECHANISMS = {
    "cns_sedation",
    "serotonin_toxicity",
    "seizure_threshold",
    "cardiovascular_stimulant",
    "lithium_toxicity",
    "metabolic_hepatic",
    "psychedelic_modulation",
    "cyp_metabolic",
    "qt_prolongation",
    "hypotension",
    "anticholinergic",
    "other",
}
LEAKED_NOTE_RX = re.compile(r"(第四[轮輪]|Round[- ]?\d+|第\s*\d+\s*ラウンド)", re.I)


def main() -> int:
    base = json.loads(BASE_PATH.read_text(encoding="utf-8"))
    jour = json.loads(JOUR_PATH.read_text(encoding="utf-8"))

    base_classes = {c["id"] for c in base["classes"]}
    jour_classes = {c["id"] for c in jour["classes"]}
    all_classes = base_classes | jour_classes

    errors: list[str] = []
    overlap = base_classes & jour_classes
    if overlap:
        errors.append(f"Duplicate class IDs across base & journal: {sorted(overlap)}")

    seen_pairs: dict[tuple[str, str], str] = {}
    for fname, doc in (("base.json", base), ("journal.json", jour)):
        for r in doc["interactions"]:
            a, b = r["a"], r["b"]
            pair = tuple(sorted((a, b)))
            if pair in seen_pairs:
                errors.append(f"Duplicate pair {a} x {b} in {fname} and {seen_pairs[pair]}")
            seen_pairs[pair] = fname

            if fname == "base.json" and (a not in base_classes or b not in base_classes):
                errors.append(f"base.json pair {a} x {b} references journal-only class")
            if a not in all_classes or b not in all_classes:
                errors.append(f"{fname} pair {a} x {b} references unknown class")
            if r.get("severity") not in VALID_SEVERITIES:
                errors.append(f"{fname} {a} x {b}: invalid severity '{r.get('severity')}'")
            mech = r.get("mechanism")
            if mech not in VALID_MECHANISMS:
                errors.append(f"{fname} {a} x {b}: invalid mechanism '{mech}'")
            if mech != "cns_sedation" and r.get("dose_weighted") is True:
                errors.append(f"{fname} {a} x {b} ({mech}): dose_weighted must be false")

            for lk in ("zh_cn", "zh_tw", "en", "ja"):
                txt = str(r.get(lk, "")).strip()
                if not txt:
                    errors.append(f"{fname} {a} x {b}: missing {lk} text")
                elif LEAKED_NOTE_RX.search(txt):
                    errors.append(f"{fname} {a} x {b} ({lk}): leaked internal audit note")

            srcs = r.get("sources") or []
            if not srcs:
                errors.append(f"{fname} {a} x {b}: empty sources[]")
            for s in srcs:
                if "Xyrem" in s and "alcohol_ghb" not in pair:
                    errors.append(f"{fname} {a} x {b}: bogus Xyrem citation")
                if "cocaethylene" in s.lower() and "stimulant" not in pair:
                    errors.append(f"{fname} {a} x {b}: bogus cocaethylene citation")
                if "Adderall" in s and not (set(pair) & {"stimulant", "sympathomimetic"}):
                    errors.append(f"{fname} {a} x {b}: bogus Adderall citation")

            rev = str(r.get("reviewed_at", ""))
            if not re.match(r"^\d{4}-\d{2}(-\d{2})?$", rev):
                errors.append(f"{fname} {a} x {b}: invalid reviewed_at '{rev}'")

    all_rules = base["interactions"] + jour["interactions"]
    low_risk = sum(1 for r in all_rules if r["severity"] == "lowRisk")
    unver_only = sum(
        1
        for r in all_rules
        if r.get("sources") and all(str(s).startswith("UNVERIFIED") for s in r["sources"])
    )
    both = sum(
        1
        for r in all_rules
        if r["severity"] == "lowRisk"
        and r.get("sources")
        and all(str(s).startswith("UNVERIFIED") for s in r["sources"])
    )
    active = sum(
        1
        for r in all_rules
        if r["severity"] != "lowRisk"
        and not (r.get("sources") and all(str(s).startswith("UNVERIFIED") for s in r["sources"]))
    )
    lookup_only = len(all_rules) - active

    for e in errors:
        print(f"[FAIL] {e}")

    print(
        f"DDI Summary: {len(all_classes)} classes (base={len(base_classes)}, journal={len(jour_classes)}), "
        f"{len(all_rules)} rules (base={len(base['interactions'])}, journal={len(jour['interactions'])})"
    )
    print(
        f"Runtime Breakdown: active={active}, lookup_only={lookup_only} "
        f"(lowRisk={low_risk}, unverified_only={unver_only}, overlap_both={both})"
    )
    print(f"Errors: {len(errors)}")
    return 1 if errors else 0


if __name__ == "__main__":
    raise SystemExit(main())
