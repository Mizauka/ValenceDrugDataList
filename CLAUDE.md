# ValenceDrugDataList：标准药理学数据集、DDI 矩阵与说明书仓

本仓维护 Valence 标准外部药物库（`valence_library.json`、`assets/data/` 下 7 个药物数据集、2 个 DDI 规则文件与 7 个说明书分片）。代码按 MIT 许可，药理与 DDI 数据按 CC BY-SA 4.0 许可。

## 谁说了算（跨仓契约真理源）

`../ValenceClient/spec/30-dataset-and-ddi.md` → 本文件 → `.agents/rules/dataset-ddi-inserts.md` → JSON 数据与测试。

- **严禁私自新增或改名 JSON 键、枚举值或 DDI 类别 ID**：一切字段必须先在 `../ValenceClient/spec/30-dataset-and-ddi.md` 登记，并与 `ValencePKPD` 严格解析器（`strict: true`）对齐。
- **严禁重新引入已清理的研究化学品（RC）或 `black_zone.json`**。
- 任何 AI 生成的产出都不署名：提交信息、PR 描述、代码注释、文档末尾严禁出现 `Co-Authored-By`、`Generated with …` 等归属行。

## 历史事故根因复盘（开工前必读，严禁重犯）

本仓曾发生过四类严重的药理学与医学事实污染事故，所有后续 Agent 必须引以为戒：

1. **DailyMed SPL 无过滤自动抓取污染说明书**：脚本仅按药物英文名前缀匹配 DailyMed，未过滤顺势疗法（`HPUS`/`homeopathic`/`suis`）、兽药（`Kavault` 猪抗生素当卡瓦、`Prascend` 马药、`Zoletil` 犬麻醉剂）、防晒化妆品/止汗露/洗手液/精华液（`SPF 30`、`deodorant`、`hand sanitizer`、`Lebody Lab`），以及局部滴眼液/外用软膏/阴道霜冒充全身给药条目。
2. **缺省 PK 模板盲填非口服药与特殊药代条目**：给仅限静脉/肌注/皮下/浸润给药的全麻药、多肽（奥曲肽）、季铵盐（甲基纳曲酮）、酯类局麻药批量塞入 `routes: ["oral"]`、`F = 0.75/1.0`、`half_life = 6 h`；把磷苯妥英前药转化半衰期（`0.25 h`）当消除半衰期；把布南色林口服表观容积 $V_1/F = 142\text{ L/kg}$ 标成真实 `vd_basis: "V1"`；漏标高首过活性代谢物 `presystemic: true`；把多周长效肌注储库（`hrt_tu`、`hrt_ev`、`hrt_mpa`）标成 `scope: "daily"`。
3. **DDI 拆类采用笛卡尔积机械克隆文案与引文**：拆分兴奋剂、血清素补充剂、全身麻醉药时用脚本批量复制旧类规则，导致非镇静机制被挂上 `"mechanism": "cns_sedation", "dose_weighted": true`、5-HTP 被挂上西酞普兰 QT 延长警告、无关配对被贴上 `Adderall`/`Cocaethylene`/`Xyrem` 文献（与 `UNVERIFIED` 混写绕过降权门控）、内部审计备注（`第四轮收窄适用面…`）直接暴露在四语文案中，且 `base.json` 混入 `journal.json` 专属类别导致单文件解析破损。
4. **三仓无联调修改**：数据仓新增 `vd_basis: "VdF"` / `"unknown"`、`estimated_params`、`ddi_class_status: "none_confirmed"` 时未同步引擎解析器并跑跨包契约测试，且变更 DDI 规则条数后未同步 `README.md` 与 `ValenceClient` 文档计数。

## 必跑校验命令

```bash
flutter pub get
flutter analyze
flutter test
```

- 每次修改 `assets/data/**` 或 `valence_library.json` 后，必须先跑通本仓 `flutter analyze && flutter test`（`test/drug_data_integrity_test.dart` 会校验 schema、半衰期途径一致性、DDI 自包含性、`dose_weighted` 机制门控及说明书防污染正则）。
- 若联动引擎或客户端，必须在 `ValenceClient` 通过临时 `pubspec_overrides.yaml` 跑通 `dataset_engine_contract_test.dart`、`curated_tiers_drift_test.dart` 与 `readme_numbers_contract_test.dart`（跑完删除 `pubspec_overrides.yaml`），并同步更新本仓 `README.md`、`ValenceClient/README.md`、`ValenceClient/README.zh-CN.md` 与 `spec/30` 中的类别/规则统计数。

## 细则

| 主题 | 路径 | 什么时候读 |
| --- | --- | --- |
| 药物 PK 参数、DDI 矩阵与说明书编写细则 | `.agents/rules/dataset-ddi-inserts.md` | 新增或修改任何药物条目、剂量分级、DDI 规则或说明书分片之前必读 |

## 技能（`.agents/skills/`）

以下按需触发的操作流程附带零依赖 Python 校验脚本，改数据前优先启用：

| Skill | 路径 | 适用场景 |
| --- | --- | --- |
| `add-or-edit-drug` | `.agents/skills/add-or-edit-drug/SKILL.md` | 新增/修改药物 PK、途径、代谢物、分级与清单计数（附 `scripts/verify_drug.py`） |
| `edit-ddi-matrix` | `.agents/skills/edit-ddi-matrix/SKILL.md` | 增删/拆分 DDI 类别与交互规则并输出四文档同步计数（附 `scripts/audit_ddi.py`） |
| `curate-package-insert` | `.agents/skills/curate-package-insert/SKILL.md` | 抓取或编写说明书分片并做五项防污染核验（附 `scripts/check_inserts.py`） |
