import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:valence_drug_data_list/valence_drug_data_list.dart';

void main() {
  test('all drug JSON datasets exist, parse cleanly, and have unique drug_ids', () {
    final allDrugAssets = [
      ...ValenceDrugAssets.coreDrugAssets,
      ...ValenceDrugAssets.journalAssetsByGroupId.values,
    ];
    final seenIds = <String, String>{};
    var totalDrugs = 0;

    for (final assetPath in allDrugAssets) {
      final relPath = ValenceDrugAssets.relativePath(assetPath);
      final file = File(relPath);
      expect(file.existsSync(), isTrue, reason: 'Missing dataset $relPath');

      final decoded = jsonDecode(file.readAsStringSync());
      expect(decoded, isA<List<dynamic>>(), reason: '$relPath must be a JSON array');
      final list = decoded as List<dynamic>;
      expect(list, isNotEmpty, reason: '$relPath must not be empty');

      for (final raw in list) {
        expect(raw, isA<Map<dynamic, dynamic>>());
        final map = raw as Map<dynamic, dynamic>;
        final drugId = map['drug_id']?.toString() ?? '';
        final name = map['name']?.toString() ?? '';
        expect(drugId, isNotEmpty, reason: 'Empty drug_id in $relPath');
        expect(name, isNotEmpty, reason: 'Empty name for $drugId in $relPath');
        expect(
          seenIds.containsKey(drugId),
          isFalse,
          reason: 'Duplicate drug_id "$drugId" in $relPath and ${seenIds[drugId]}',
        );
        seenIds[drugId] = relPath;
        totalDrugs++;
      }
    }

    expect(totalDrugs, greaterThan(50));
  });

  test('DDI JSON datasets define valid classes and valid interaction references', () {
    final classIds = <String>{};
    final interactions = <Map<String, dynamic>>[];

    for (final assetPath in ValenceDrugAssets.ddiAssets) {
      final relPath = ValenceDrugAssets.relativePath(assetPath);
      final file = File(relPath);
      expect(file.existsSync(), isTrue, reason: 'Missing DDI dataset $relPath');

      final decoded = jsonDecode(file.readAsStringSync()) as Map<String, dynamic>;
      final classes = decoded['classes'] as List<dynamic>? ?? const [];
      for (final c in classes) {
        final m = Map<String, dynamic>.from(c as Map);
        final id = m['id']?.toString() ?? '';
        expect(id, isNotEmpty);
        classIds.add(id);
      }
      final rules = decoded['interactions'] as List<dynamic>? ?? const [];
      for (final r in rules) {
        interactions.add(Map<String, dynamic>.from(r as Map));
      }
    }

    expect(classIds, isNotEmpty);
    expect(classIds.contains('alcohol'), isTrue);
    expect(classIds.contains('alcohol_ghb'), isTrue);
    expect(classIds.contains('lithium'), isTrue);
    expect(classIds.contains('antipsychotic'), isTrue);
    expect(classIds.contains('sedating_antidepressant'), isTrue);
    expect(classIds.contains('mood_stabilizer_anticonvulsant'), isTrue);
    expect(classIds.contains('gabapentinoid'), isTrue);
    expect(classIds.contains('sedating_antihistamine'), isTrue);
    expect(interactions, isNotEmpty);
    final seenPairKeys = <String>{};
    for (final r in interactions) {
      final a = r['a']?.toString() ?? '';
      final b = r['b']?.toString() ?? '';
      expect(classIds.contains(a), isTrue, reason: 'Unknown DDI class "$a"');
      expect(classIds.contains(b), isTrue, reason: 'Unknown DDI class "$b"');
      expect(a, isNot(equals(b)));
      final sortedPair = ([a, b]..sort()).join('::');
      expect(
        seenPairKeys.add(sortedPair),
        isTrue,
        reason: 'Duplicate DDI interaction pair "$sortedPair"',
      );
    }

    // Every non-empty ddi_class referenced by any drug dataset must exist
    final allDrugsById = <String, Map<dynamic, dynamic>>{};
    final alcoholClassDrugIds = <String>[];
    for (final assetPath in [
      ...ValenceDrugAssets.coreDrugAssets,
      ...ValenceDrugAssets.journalAssetsByGroupId.values,
    ]) {
      final relPath = ValenceDrugAssets.relativePath(assetPath);
      final list = jsonDecode(File(relPath).readAsStringSync()) as List<dynamic>;
      for (final raw in list) {
        final m = raw as Map<dynamic, dynamic>;
        final id = m['drug_id']?.toString() ?? '';
        allDrugsById[id] = m;
        final cls = m['ddi_class']?.toString().trim() ?? '';
        if (cls.isNotEmpty) {
          expect(
            classIds.contains(cls),
            isTrue,
            reason: 'Unknown ddi_class "$cls" on $id in $relPath',
          );
        }
        if (cls == 'alcohol') {
          alcoholClassDrugIds.add(id);
        }
      }
    }

    // Strict alcohol isolation: ONLY ethanol belongs to ddi_class == 'alcohol'
    expect(alcoholClassDrugIds, equals(['journal_alcohol']));

    // Spot-check psychiatric clinical safety metadata & mechanism classifications
    expect(allDrugsById['journal_lithium']?['ddi_class'], 'lithium');
    expect(allDrugsById['journal_risperidone']?['ddi_class'], 'antipsychotic');
    expect(allDrugsById['journal_quetiapine']?['category'], 'Antipsychotic');
    expect(allDrugsById['journal_quetiapine']?['ddi_class'], 'antipsychotic');
    expect(allDrugsById['journal_trazodone']?['category'], 'Antidepressant');
    expect(
      allDrugsById['journal_trazodone']?['ddi_class'],
      'sedating_antidepressant',
    );
    expect(
      allDrugsById['journal_mirtazapine']?['ddi_class'],
      'sedating_antidepressant',
    );
    expect(
      allDrugsById['journal_valproic_acid']?['ddi_class'],
      'mood_stabilizer_anticonvulsant',
    );
    expect(
      allDrugsById['journal_lamotrigine']?['ddi_class'],
      'mood_stabilizer_anticonvulsant',
    );
    expect(
      allDrugsById['journal_carbamazepin']?['ddi_class'],
      'mood_stabilizer_anticonvulsant',
    );
    expect(allDrugsById['journal_carbamazepin']?['pd_mode'], 'occupancy');
    expect(allDrugsById['journal_pregabalin']?['ddi_class'], 'gabapentinoid');
    expect(
      allDrugsById['journal_diphenhydramine']?['ddi_class'],
      'sedating_antihistamine',
    );
    expect(allDrugsById['journal_ghb']?['ddi_class'], 'alcohol_ghb');
    expect(allDrugsById['journal_phenobarbital']?['ddi_class'], 'alcohol_ghb');

    // Non-depressants / mild aids must never be tagged alcohol or alcohol_ghb
    for (final nonDepId in [
      'journal_nicotine',
      'journal_melatonin',
      'journal_propranolol',
      'journal_flumazenil',
      'journal_l_menthol',
      'journal_atazanavir',
    ]) {
      final cls = allDrugsById[nonDepId]?['ddi_class'];
      expect(cls, isNot('alcohol_ghb'), reason: '$nonDepId must not be alcohol_ghb');
      expect(cls, isNot('alcohol'), reason: '$nonDepId must not be alcohol');
    }

    // Lithium + alcohol copy must stay isolated to alcohol, never lithium + valproate/trazodone
    Map<String, dynamic>? findRule(String x, String y) {
      for (final r in interactions) {
        final a = r['a']?.toString();
        final b = r['b']?.toString();
        if ((a == x && b == y) || (a == y && b == x)) return r;
      }
      return null;
    }

    final liAlcohol = findRule('lithium', 'alcohol');
    expect(liAlcohol, isNotNull);
    expect(liAlcohol?['severity'], 'caution');
    expect(liAlcohol?['zh_cn'].toString(), contains('饮酒'));

    final liValproate = findRule('lithium', 'mood_stabilizer_anticonvulsant');
    expect(liValproate, isNotNull);
    expect(liValproate?['severity'], 'lowRisk');
    expect(liValproate?['zh_cn'].toString(), isNot(contains('饮酒')));

    final liTrazodone = findRule('lithium', 'sedating_antidepressant');
    expect(liTrazodone, isNotNull);
    expect(liTrazodone?['severity'], 'lowRisk');
    expect(liTrazodone?['zh_cn'].toString(), isNot(contains('饮酒')));
  });

  test('all curated drugs satisfy canonical model_type, routes, and PK parameter bounds', () {
    const validModelTypes = {
      'one_compartment',
      'two_compartment',
      'multi_compartment',
      'bi_exponential',
      'zero_order_patch',
      'widmark_bac',
      'tracked_only',
    };
    const validSeverities = {
      'danger',
      'unsafe',
      'caution',
      'synergy',
      'low_risk',
      'lowRisk',
    };

    for (final assetPath in [
      ...ValenceDrugAssets.coreDrugAssets,
      ...ValenceDrugAssets.journalAssetsByGroupId.values,
    ]) {
      final relPath = ValenceDrugAssets.relativePath(assetPath);
      final list = jsonDecode(File(relPath).readAsStringSync()) as List<dynamic>;
      for (final raw in list) {
        final m = raw as Map<dynamic, dynamic>;
        final id = m['drug_id']?.toString() ?? '';
        final modelType = m['model_type']?.toString() ?? '';
        expect(
          validModelTypes.contains(modelType),
          isTrue,
          reason: '$id in $relPath has invalid model_type "$modelType"',
        );
        final routes = m['routes'];
        expect(
          routes is List && routes.isNotEmpty,
          isTrue,
          reason: '$id in $relPath missing non-empty routes',
        );
        if (modelType == 'tracked_only' || m['tracked_only'] == true) continue;
        final params = (m['parameters'] as Map?) ?? const {};
        final vd = params['volume_of_distribution'];
        expect(
          vd is num && vd > 0,
          isTrue,
          reason: '$id in $relPath missing positive volume_of_distribution',
        );
        if (modelType == 'multi_compartment') {
          for (final k in ['k1_fast', 'k1_slow', 'hydrolysis_k2', 'depot_clearance']) {
            final v = params[k];
            expect(v is num && v > 0, isTrue, reason: '$id missing positive $k');
          }
        } else {
          final hl = params['half_life'];
          final ka = params['ka'];
          final f = params['bioavailability'];
          expect(hl is num && hl > 0, isTrue, reason: '$id invalid half_life=$hl');
          expect(ka is num && ka > 0, isTrue, reason: '$id invalid ka=$ka');
          expect(
            f is num && f > 0 && f <= 1.0,
            isTrue,
            reason: '$id invalid bioavailability=$f',
          );
        }
      }
    }

    const validMechanisms = {
      'cns_sedation',
      'serotonin_toxicity',
      'seizure_threshold',
      'cardiovascular_stimulant',
      'lithium_toxicity',
      'metabolic_hepatic',
      'psychedelic_modulation',
      'other',
    };

    // Verify all DDI interactions have valid severities, mechanism, dose_weighted, and 4-locale summaries
    for (final assetPath in ValenceDrugAssets.ddiAssets) {
      final relPath = ValenceDrugAssets.relativePath(assetPath);
      final decoded = jsonDecode(File(relPath).readAsStringSync()) as Map<String, dynamic>;
      for (final raw in (decoded['interactions'] as List<dynamic>? ?? const [])) {
        final r = raw as Map<dynamic, dynamic>;
        final sev = r['severity']?.toString() ?? '';
        expect(validSeverities.contains(sev), isTrue, reason: 'Invalid severity "$sev" in $relPath');
        final mech = r['mechanism']?.toString() ?? '';
        expect(
          validMechanisms.contains(mech),
          isTrue,
          reason: 'Invalid mechanism "$mech" for ${r['a']}+${r['b']} in $relPath',
        );
        expect(
          r['dose_weighted'] is bool,
          isTrue,
          reason: 'Missing bool dose_weighted for ${r['a']}+${r['b']} in $relPath',
        );
        for (final locKey in ['zh_cn', 'zh_tw', 'en', 'ja']) {
          expect(
            (r[locKey]?.toString().trim() ?? '').isNotEmpty,
            isTrue,
            reason: 'Missing $locKey summary for ${r['a']}+${r['b']} in $relPath',
          );
        }
        final sources = r['sources'];
        expect(
          sources is List &&
              sources.isNotEmpty &&
              sources.every((s) => s is String && s.trim().isNotEmpty),
          isTrue,
          reason: 'Missing non-empty sources[] for ${r['a']}+${r['b']} in $relPath',
        );
        final reviewedAt = r['reviewed_at']?.toString().trim() ?? '';
        expect(
          RegExp(r'^\d{4}-\d{2}(-\d{2})?$').hasMatch(reviewedAt),
          isTrue,
          reason: 'Invalid reviewed_at "$reviewedAt" for ${r['a']}+${r['b']} in $relPath',
        );
      }
    }
  });

  test('all dosage_tiers and package insert shards satisfy strict clinical invariants', () {
    final validDrugIds = <String>{};
    var tieredCount = 0;

    void checkTierMap(String label, Map<dynamic, dynamic> t) {
      final light = (t['light'] as num?)?.toDouble();
      final common = (t['common'] as num?)?.toDouble();
      final strong = (t['strong'] as num?)?.toDouble();
      final danger = (t['danger'] as num?)?.toDouble();
      final unit = t['unit']?.toString().trim() ?? '';
      expect(unit, isNotEmpty, reason: '$label missing dosage_tiers.unit');
      expect(
        light != null &&
            common != null &&
            strong != null &&
            danger != null &&
            light > 0 &&
            common >= light &&
            strong >= common &&
            danger > strong,
        isTrue,
        reason: '$label invalid tier ordering: $light/$common/$strong/$danger',
      );
    }

    for (final assetPath in [
      ...ValenceDrugAssets.coreDrugAssets,
      ...ValenceDrugAssets.journalAssetsByGroupId.values,
    ]) {
      final relPath = ValenceDrugAssets.relativePath(assetPath);
      final list = jsonDecode(File(relPath).readAsStringSync()) as List<dynamic>;
      for (final raw in list) {
        final m = raw as Map<dynamic, dynamic>;
        final id = m['drug_id']?.toString() ?? '';
        validDrugIds.add(id);
        final dt = m['dosage_tiers'];
        if (dt != null) {
          expect(dt, isA<Map<dynamic, dynamic>>(), reason: '$id dosage_tiers must be a map');
          final dtMap = dt as Map<dynamic, dynamic>;
          checkTierMap(id, dtMap);
          if (dtMap['routes'] is Map) {
            (dtMap['routes'] as Map).forEach((rk, rv) {
              expect(rv, isA<Map<dynamic, dynamic>>());
              checkTierMap('$id[$rk]', rv as Map<dynamic, dynamic>);
            });
          }
          tieredCount++;
        }
      }
    }
    expect(tieredCount, greaterThan(150));

    var insertCount = 0;
    for (final entry in ValenceDrugAssets.insertAssetsByShard.entries) {
      final relPath = ValenceDrugAssets.relativePath(entry.value);
      final file = File(relPath);
      expect(file.existsSync(), isTrue, reason: 'Missing insert shard $relPath');
      final decoded = jsonDecode(file.readAsStringSync());
      expect(decoded, isA<Map<dynamic, dynamic>>(), reason: '$relPath must be a JSON object');
      final shard = decoded as Map<dynamic, dynamic>;
      shard.forEach((k, v) {
        final id = k.toString();
        expect(validDrugIds.contains(id), isTrue, reason: 'Orphan insert "$id" in $relPath');
        expect(v, isA<Map<dynamic, dynamic>>());
        final rec = v as Map<dynamic, dynamic>;
        expect((rec['source']?.toString().trim() ?? ''), isNotEmpty, reason: 'Insert "$id" missing source');
        const contentFields = [
          'boxed_warning',
          'indications',
          'dosage_and_administration',
          'dosage_forms_and_strengths',
          'contraindications',
          'warnings',
          'adverse_reactions',
          'drug_interactions',
          'overdosage',
          'pharmacokinetics',
          'harm_reduction_notes',
        ];
        final hasAnyContent = contentFields.any(
          (f) => (rec[f]?.toString().trim() ?? '').isNotEmpty,
        );
        expect(hasAnyContent, isTrue, reason: 'Empty stub insert "$id" in $relPath');
        insertCount++;
      });
    }
    expect(insertCount, greaterThan(450));
  });

  test('valence_library.json manifest is valid and excludes black_zone / RC entries', () {
    final manifestFile = File('valence_library.json');
    expect(manifestFile.existsSync(), isTrue);
    final manifest = jsonDecode(manifestFile.readAsStringSync()) as Map<String, dynamic>;

    expect(manifest['schema_version'], equals(1));
    expect((manifest['id'] as String?)?.isNotEmpty, isTrue);
    expect((manifest['name'] as String?)?.isNotEmpty, isTrue);
    expect((manifest['version'] as String?)?.isNotEmpty, isTrue);

    final datasets = manifest['datasets'] as List<dynamic>;
    expect(datasets.length, equals(7));
    final seenDatasetIds = <String>{};
    final allDrugIds = <String>{};
    for (final raw in datasets) {
      final ds = Map<String, dynamic>.from(raw as Map);
      final id = ds['id'] as String;
      final path = ds['path'] as String;
      expect(seenDatasetIds.add(id), isTrue, reason: 'Duplicate dataset id $id');
      expect(File(path).existsSync(), isTrue, reason: 'Missing dataset $path');
      final arr = jsonDecode(File(path).readAsStringSync()) as List<dynamic>;
      expect(arr, isNotEmpty);
      for (final item in arr) {
        allDrugIds.add((item as Map)['drug_id'].toString());
      }
    }

    // Ensure black_zone and known RC substances are absent
    expect(File('assets/data/journal/black_zone.json').existsSync(), isFalse);
    expect(File('assets/data/inserts/black_zone.json').existsSync(), isFalse);
    for (final forbiddenRc in [
      'journal_25i_nbome',
      'journal_4_aco_dmt',
      'journal_2_fdck',
      'journal_clonazolam',
      'journal_jwh_018',
      'journal_isotonitazene',
      'journal_o_desmethyltramadol',
    ]) {
      expect(allDrugIds.contains(forbiddenRc), isFalse, reason: 'RC $forbiddenRc must be removed');
    }

    // Ensure DDI and insert files listed in manifest exist
    for (final path in (manifest['ddi'] as List<dynamic>).cast<String>()) {
      expect(File(path).existsSync(), isTrue, reason: 'Missing DDI file $path');
    }
    for (final path in (manifest['inserts'] as List<dynamic>).cast<String>()) {
      expect(File(path).existsSync(), isTrue, reason: 'Missing insert file $path');
    }
  });
}
