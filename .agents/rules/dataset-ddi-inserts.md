# 药物 PK 参数、DDI 矩阵与说明书编写细则

适用：新增或修改 `assets/data/` 下任何药物记录、`assets/data/ddi/*.json` 交互规则或 `assets/data/inserts/*.json` 说明书分片之前。

## 1. 药物条目与定量 PK 字段核查清单

1. **给药途径（`routes`）与生物利用度（`bioavailability`）**：
   - 先核查人类临床真实给药途径：静脉/肌注/皮下专用的麻醉药、血管活性药、多肽（如奥曲肽、催产素）、前药（磷苯妥英）严禁保留模板默认 `"oral"` 途径或 `F = 0.75`。静脉推注途径必须设 `bioavailability: 1.0, ka: 60.0`（`route_params.intravenous.iv_bolus: 1`）。
   - 极低口服生物利用度药物（季铵盐甲基纳曲酮 `~0.01`、氯贝胆碱 `~0.10`、大麻酚 `~0.10`、布南色林 `~0.05`、鼻喷催产素 `~0.02`）必须如实填写，严禁回填 `0.75` 或 `1.0`。
   - 微克级药物（石杉碱甲、可乐定、舒芬太尼、LSD 等）或国际单位药物（催产素 `IU`，须配 `parameters.iu_potency_mg_per_iu`）必须逐级核对 `dose_unit`、`routes[].unit` 与 `dosage_tiers.unit` 一致。
2. **半衰期（`half_life`）与消除速率（`k_clear`）同步**：
   - 每次修改 `parameters.half_life`，必须同步重算 `parameters.k_clear = round(ln(2) / half_life, 6)`，并同步更新 `route_params.*` 中的 `half_life` 与 `k_clear`（除芬太尼透皮贴、黄体酮直肠等明确吸收限速翻转动力学外，消除半衰期与给药途径无关，`drug_data_integrity_test.dart` 会强制断言）。
   - 快速水解前药（如磷苯妥英）的一室参数必须填**活性产物**（苯妥英 `t1/2 ≈ 18 h, Vd ≈ 0.65 L/kg`）的消除参数，把前药水解速率体现在吸收/生成速率 `ka` 上，严禁把前药血浆消失半衰期（15 分钟）当成药效消除半衰期。
   - 不可逆抑制剂与囊泡耗竭剂（不可逆 MAOI、呋喃唑酮、沙芬酰胺、双硫仑、利血平）必须同时填写真实血浆半衰期与顶层 `ddi_washout_h`（如 `336.0`），严禁用虚构长半衰期代替 `ddi_washout_h`。
3. **分布容积基准（`vd_basis`）与盐基/前药折算**：
   - 口服药代文献给出的 $V_z/F$ 或 $V_{ss}/F$（典型特征是数值远超 20–50 L/kg 且口服 $F \ll 1$，如布南色林 `142 L/kg, F = 0.05`）必须标记 `"vd_basis": "VdF"`（或 `"Vd/F"`），否则引擎会重复乘 $F$。未核实出明确基准的填 `"unknown"`。
   - 盐或酯前药按盐质量给药时，必须在 `parameters.equivalence_factor` 标明活性游离碱/离子质量产率（如碳酸锂 `0.1879` 并配 `molar_stoichiometry: 2.0`；二甲磺酸赖右苯丙胺 `MW = 455.59, equivalence_factor = 0.2968`；盐酸甲氯芬酯 `0.8761`）。`alias_of` 别名记录自身也必须保留正确的 `molecular_weight` 与 `equivalence_factor`。
4. **活性代谢物（`active_metabolite`）**：
   - 口服高首过转化为活性代谢物的药物（安非他酮 `F ≈ 0.25`、文拉法辛 `F ≈ 0.45`、右美沙芬 `F ≈ 0.11`）必须开启 `"presystemic": true` 并填写 `"oral_absorption_frac"`。
   - `potency_ratio` 只代表相对母药的药效学权重；物理血药曲线是否相加由 `"active_moiety_sum"` 控制：AGNP 活性总和 TDM 药物（氟西汀、文拉法辛、安非他酮、利培酮、阿米替林、丙米嗪、氯米帕明）设 `true`，仅测母药 TDM（氯氮平、卡马西平）或异构前药（可待因→吗啡、曲马多→M1、右美沙芬→右啡烷、地西泮→去甲地西泮）设 `false`。
5. **剂量分级（`dosage_tiers`）与 `curated_tiers_drift_test` 联动**：
   - 多周/多天油剂肌注或埋植剂（`hrt_tu`、`hrt_ev`、`hrt_mpa` 的 `injection`/`sc` 途径、`hrt_t` 的 `pellet` 途径）必须显式写 `"scope": "single"`，同记录下的口服/舌下途径必须显式写 `"scope": "daily"`。
   - 改动 `ValenceClient/test/contract/curated_tiers_drift_test.dart` 中 75 个 `_kCuratedIds` 的顶层 `dosage_tiers` 时，**必须**同步更新 `ValencePKPD/lib/src/pd/dosage_tiers.dart` 的 `_kCuratedDosageTiers`。

## 2. DDI 类别与规则编写规范

- **文件边界自包含**：`assets/data/ddi/base.json` 内的所有 `interactions` 两端类别（`a`、`b`）必须 100% 定义在 `base.json` 的 `classes` 中；凡任一端涉及 `journal.json` 专属类别（`journal_only_classes`）的规则，一律放进 `assets/data/ddi/journal.json`。
- **禁止跨机制开 `dose_weighted`**：只有 `"mechanism": "cns_sedation"` 的规则允许设 `"dose_weighted": true`；其余机制（`serotonin_toxicity`、`cyp_metabolic`、`qt_prolongation`、`lithium_toxicity`、`cardiovascular_stimulant`、`hypotension`、`seizure_threshold`、`metabolic_hepatic`、`anticholinergic`、`psychedelic_modulation`、`other`）必须设 `"dose_weighted": false`。
- **个体高危机制用专类或 `secondary_ddi_classes` 挂载**：
  - 强/中效 CYP 抑制剂（氟伏沙明、维洛沙秦、氟西汀、帕罗西汀、安非他酮、奎尼丁、胺碘酮、米非司酮、非尔氨酯等）挂载 `"cyp_inhibitor"`；
  - CredibleMeds Known-Risk TdP 精神科/镇痛药（西酞普兰、艾司西酞普兰、美沙酮、氟哌啶醇、匹莫齐特、硫利达嗪、齐拉西酮、氨磺必利、舒托必利、氟哌利多、可卡因、羟嗪等）挂载 `"qt_prolonging"`；
  - 苯基哌啶类/血清素能阿片（哌替啶、他喷他多、左啡诺、美沙酮、芬太尼族、右丙氧芬、喷他佐辛）挂载 `"serotonergic_opioid"`；
  - NSAID、PDE5 抑制剂、双硫仑分别使用独立类 `nsaid`、`pde5_inhibitor`、`disulfiram`，不得塞入 `cyp_inhibitor` 或 `none_confirmed`。
- **文案与文献洁净度**：
  - 四语文案（`zh_cn`、`zh_tw`、`en`、`ja`）直接面向终端用户，严禁写入任何内部审计过程批注（如 `第四轮收窄适用面…`、`Round-4…`）。
  - `sources` 必须与该配对的真实药理机制直接对应：严禁把 `UNVERIFIED:...` 与不相关的 FDA 标签混写在同一数组内，严禁在不含可卡因/兴奋剂的规则引用 `cocaethylene`、在不含 GHB 的规则引用 `Xyrem`。

## 3. 说明书分片（`assets/data/inserts/*.json`）防污染清单

引入或更新任何说明书文本前，必须逐条人工或脚本核验以下五项匹配：
1. **物种匹配**：严禁混入兽药标签（拦截 `veterinary`、`for dogs/cats/horses/swine/cattle`、`Prascend`、`Zoletil`、`Kavault`）。
2. **药典类别匹配**：严禁混入顺势疗法（拦截 `homeopathic`、`HPUS`、`suis`、`10X/30C`、`Remedy Makers`）或化妆品/日化品（拦截 `SPF`、`sunscreen`、`deodorant`、`antiperspirant`、`hand sanitizer`、`face serum`、`shampoo`）。
3. **给药途径与全身/局部剂型匹配**：药物主记录为全身口服/注射时，严禁使用滴眼液（`ophthalmic solution`、`instill 1 drop in eye`）、外用软膏/贴膏、痔疮喷雾、头皮育发喷雾或局部阴道霜（`vaginal cream`）的说明书。
4. **单方 vs 复方区分**：若药物条目为单方成分（如克拉维酸、唑拉西泮），说明书必须明确指出其单方药理定位及复方背景，不得把复方伙伴（阿莫西林、替来他明）的剂量直接冒充为该单方剂量。
5. **非处方植物/补充剂实事求是**：DailyMed 无合格人类单方处方标签的植物或膳食补充剂（卡瓦、蓝莲花、马黛茶、可可、褪黑素、5-HTP、肌酸、石杉碱甲、南非醉茄、姜黄素等），一律编写基于 EMA HMPC / WHO / NIH LiverTox / 中国药典 / 同行评审临床药理的权威综述卡片，宁缺毋滥，绝不抓取垃圾 OTC 顺势/日化 SPL 充数。
