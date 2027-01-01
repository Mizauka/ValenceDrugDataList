#!/usr/bin/env python3
"""Verify ValenceDrugDataList drug records: k_clear sync, manifest counts, DDI class refs, and curated ID overlap."""
import json
import math
import re
import sys
from pathlib import Path

REPO_ROOT = Path(__file__).resolve().parents[4]
MANIFEST_PATH = REPO_ROOT / "valence_library.json"
CLIENT_DRIFT_TEST = REPO_ROOT.parent / "ValenceClient/test/contract/curated_tiers_drift_test.dart"
APPARENT_HL_EXCEPTIONS = {"journal_fentanyl:transdermal", "hrt_p4:rectal"}


def load_curated_ids() -> set[str]:
    if not CLIENT_DRIFT_TEST.exists():
        return set()
    text = CLIENT_DRIFT_TEST.read_text(encoding="utf-8")
    m = re.search(r"_kCuratedIds\s*=\s*\{(.*?)\};", text, re.S)
    if not m:
        return set()
    return set(re.findall(r"'([^']+)'", m.group(1)))


def main() -> int:
    targets = set(sys.argv[1:])
    manifest = json.loads(MANIFEST_PATH.read_text(encoding="utf-8"))
    curated_ids = load_curated_ids()

    class_ids: set[str] = set()
    for ddi_rel in manifest["ddi"]:
        ddi = json.loads((REPO_ROOT / ddi_rel).read_text(encoding="utf-8"))
        for c in ddi.get("classes", []):
            class_ids.add(c["id"])

    errors: list[str] = []
    warnings: list[str] = []
    seen_ids: dict[str, str] = {}
    actual_total = 0

    for ds in manifest["datasets"]:
        ds_path = REPO_ROOT / ds["path"]
        records = json.loads(ds_path.read_text(encoding="utf-8"))
        actual_total += len(records)
        if ds["count"] != len(records):
            errors.append(
                f"Manifest count mismatch for {ds['path']}: manifest={ds['count']} actual={len(records)}"
            )
        for rec in records:
            did = rec["drug_id"]
            if did in seen_ids:
                errors.append(f"Duplicate drug_id {did} in {ds['path']} and {seen_ids[did]}")
            seen_ids[did] = ds["path"]

            if targets and did not in targets:
                continue

            if did in curated_ids and targets:
                warnings.append(
                    f"{did} is in _kCuratedIds (75 curated fallbacks): any dosage_tiers edit MUST be mirrored in ValencePKPD/lib/src/pd/dosage_tiers.dart"
                )

            params = rec.get("parameters") or {}
            hl = params.get("half_life")
            kc = params.get("k_clear")
            if isinstance(hl, (int, float)) and hl > 0 and isinstance(kc, (int, float)):
                expected_kc = math.log(2.0) / hl
                if abs(kc - expected_kc) > max(1e-4, 0.02 * expected_kc):
                    errors.append(
                        f"{did}: k_clear={kc} diverges from ln(2)/half_life={expected_kc:.6f} (half_life={hl})"
                    )

            rp = rec.get("route_params") or {}
            if isinstance(hl, (int, float)) and hl > 0 and isinstance(rp, dict):
                for rname, rv in rp.items():
                    if isinstance(rv, dict) and isinstance(rv.get("half_life"), (int, float)):
                        if f"{did}:{rname}" not in APPARENT_HL_EXCEPTIONS and rv["half_life"] != hl:
                            errors.append(
                                f"{did}: route_params.{rname}.half_life={rv['half_life']} != parameters.half_life={hl}"
                            )

            if rec.get("dose_unit") == "IU" and not (
                isinstance(params.get("iu_potency_mg_per_iu"), (int, float))
                and params["iu_potency_mg_per_iu"] > 0
            ):
                warnings.append(f"{did}: dose_unit is IU without positive parameters.iu_potency_mg_per_iu")

            cls = rec.get("ddi_class")
            status = rec.get("ddi_class_status")
            if cls and status:
                errors.append(f"{did}: cannot set both ddi_class={cls} and ddi_class_status={status}")
            elif not cls and status != "none_confirmed":
                errors.append(f"{did}: missing ddi_class or ddi_class_status='none_confirmed'")
            if cls and cls not in class_ids:
                errors.append(f"{did}: unknown ddi_class '{cls}'")
            for sec in rec.get("secondary_ddi_classes") or []:
                if sec not in class_ids:
                    errors.append(f"{did}: unknown secondary_ddi_classes '{sec}'")
                if sec == cls:
                    errors.append(f"{did}: secondary_ddi_classes repeats primary '{cls}'")

            am = rec.get("active_metabolite")
            if isinstance(am, dict):
                am_cls = am.get("ddi_class")
                if am_cls and am_cls not in class_ids:
                    errors.append(f"{did}: unknown active_metabolite.ddi_class '{am_cls}'")

    if manifest["substance_count"] != actual_total:
        errors.append(
            f"Manifest substance_count={manifest['substance_count']} != actual total={actual_total}"
        )

    if targets:
        missing = sorted(targets - set(seen_ids))
        for m in missing:
            errors.append(f"Target drug_id not found: {m}")

    for w in warnings:
        print(f"[WARN] {w}")
    for e in errors:
        print(f"[FAIL] {e}")

    checked = len(targets) if targets else actual_total
    print(f"Checked {checked} drug record(s) (catalog total={actual_total}): {len(errors)} error(s), {len(warnings)} warning(s).")
    return 1 if errors else 0


if __name__ == "__main__":
    raise SystemExit(main())
