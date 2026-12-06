/// Canonical Flutter package asset paths and dataset manifest for
/// `valence_drug_data_list`.
class ValenceDrugAssets {
  const ValenceDrugAssets._();

  static const String packagePrefix = 'packages/valence_drug_data_list/';

  // Core medical & HRT datasets
  static const String hrtDrugs = '${packagePrefix}assets/data/hrtDrugs.json';
  static const String generalOtcSupplements =
      '${packagePrefix}assets/data/general/general_otc_supplements.json';
  static const String generalPrescription =
      '${packagePrefix}assets/data/general/general_prescription.json';

  // Journal / Psychoactive / Psychiatric datasets
  static const String journalCommon =
      '${packagePrefix}assets/data/journal/common_psychoactive.json';
  static const String journalPrescription =
      '${packagePrefix}assets/data/journal/prescription_psychiatric.json';
  static const String journalChinaClass2 =
      '${packagePrefix}assets/data/journal/china_class2.json';
  static const String journalChinaClass1 =
      '${packagePrefix}assets/data/journal/china_class1.json';
  static const String journalBlackZone =
      '${packagePrefix}assets/data/journal/black_zone.json';

  // Drug-Drug Interaction (DDI) datasets
  static const String ddiBase = '${packagePrefix}assets/data/ddi/base.json';
  static const String ddiJournal =
      '${packagePrefix}assets/data/ddi/journal.json';

  // Package insert & harm-reduction monograph shards (lazy-loaded on demand)
  static const String insertHrt =
      '${packagePrefix}assets/data/inserts/hrt.json';
  static const String insertGeneralOtc =
      '${packagePrefix}assets/data/inserts/general_otc_supplements.json';
  static const String insertGeneralPrescription =
      '${packagePrefix}assets/data/inserts/general_prescription.json';
  static const String insertJournalCommon =
      '${packagePrefix}assets/data/inserts/common_psychoactive.json';
  static const String insertJournalPrescription =
      '${packagePrefix}assets/data/inserts/prescription_psychiatric.json';
  static const String insertJournalChinaClass2 =
      '${packagePrefix}assets/data/inserts/china_class2.json';
  static const String insertJournalChinaClass1 =
      '${packagePrefix}assets/data/inserts/china_class1.json';
  static const String insertJournalBlackZone =
      '${packagePrefix}assets/data/inserts/black_zone.json';

  static const Map<String, String> insertAssetsByShard = {
    'hrt': insertHrt,
    'general_otc': insertGeneralOtc,
    'general_prescription': insertGeneralPrescription,
    'common': insertJournalCommon,
    'prescription': insertJournalPrescription,
    'china_class2': insertJournalChinaClass2,
    'china_class1': insertJournalChinaClass1,
    'black_zone': insertJournalBlackZone,
  };

  static const List<String> coreDrugAssets = [
    hrtDrugs,
    generalOtcSupplements,
    generalPrescription,
  ];

  static const Map<String, String> journalAssetsByGroupId = {
    'common': journalCommon,
    'prescription': journalPrescription,
    'china_class2': journalChinaClass2,
    'china_class1': journalChinaClass1,
    'black_zone': journalBlackZone,
  };

  static const List<String> ddiAssets = [ddiBase, ddiJournal];

  /// Relative repo paths (without `packages/valence_drug_data_list/` prefix)
  /// useful for non-Flutter scripts or direct filesystem tooling.
  static String relativePath(String packageAssetPath) =>
      packageAssetPath.startsWith(packagePrefix)
      ? packageAssetPath.substring(packagePrefix.length)
      : packageAssetPath;
}
