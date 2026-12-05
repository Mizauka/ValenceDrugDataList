# ValenceDrugDataList

Curated pharmacological drug database and drug–drug interaction (DDI) JSON datasets for **The Valence Project**.

## Datasets (`assets/data/`)

- **HRT & Endocrine**: `assets/data/hrtDrugs.json`
- **General Medical**:
  - `assets/data/general/general_otc_supplements.json`
  - `assets/data/general/general_prescription.json`
- **Journal / Psychiatric / Psychoactive**:
  - `assets/data/journal/common_psychoactive.json`
  - `assets/data/journal/prescription_psychiatric.json`
  - `assets/data/journal/china_class2.json`
  - `assets/data/journal/china_class1.json`
  - `assets/data/journal/black_zone.json`
- **DDI Safety Matrix**:
  - `assets/data/ddi/base.json`
  - `assets/data/ddi/journal.json`

## Flutter Usage

```dart
import 'package:flutter/services.dart' show rootBundle;
import 'package:valence_drug_data_list/valence_drug_data_list.dart';

final hrtJson = await rootBundle.loadString(ValenceDrugAssets.hrtDrugs);
```

## Licensing & Attribution

- **Package code (`lib/`, `test/`)**: licensed under the **MIT License** — see [`LICENSE`](LICENSE).
- **Upstream HRT PK references**: portions of the HRT pharmacokinetic parameter definitions are referenced from [Oyama's HRT Tracker](https://github.com/SmirnovaOyama/Oyama-s-HRT-Tracker) (Copyright (c) 2025 Joseph Smirnova Oyama), licensed under the **MIT License** (preserved in [`LICENSE`](LICENSE)).
- **Pharmacological & DDI datasets (`assets/data/`)**: licensed under **Creative Commons Attribution-ShareAlike 4.0 International (CC BY-SA 4.0)** — see [`LICENSE-DATA`](LICENSE-DATA). Includes curated open-access pharmacology references (PsychonautWiki, TripSit combination matrix, AGNP TDM consensus & published PK/PD literature).

