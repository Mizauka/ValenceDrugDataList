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
