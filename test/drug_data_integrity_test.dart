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
        for (final secondary
            in (m['secondary_ddi_classes'] as List<dynamic>? ?? const [])) {
          expect(
            classIds.contains(secondary.toString()),
            isTrue,
            reason:
                'Unknown secondary_ddi_classes "$secondary" on $id in $relPath',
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
      'valproate',
    );
    expect(
      allDrugsById['journal_lamotrigine']?['ddi_class'],
      'lamotrigine',
    );
    expect(
      allDrugsById['journal_carbamazepin']?['ddi_class'],
      'enzyme_inducing_anticonvulsant',
    );
    expect(allDrugsById['journal_carbamazepin']?['pd_mode'], 'occupancy');
    expect(allDrugsById['journal_pregabalin']?['ddi_class'], 'gabapentinoid');
    expect(
      allDrugsById['journal_diphenhydramine']?['ddi_class'],
      'sedating_antihistamine',
    );
    expect(allDrugsById['journal_ghb']?['ddi_class'], 'alcohol_ghb');
    expect(allDrugsById['journal_phenobarbital']?['ddi_class'], 'enzyme_inducing_anticonvulsant');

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
    expect(liValproate?['severity'], 'caution');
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
      'cyp_metabolic',
      'qt_prolongation',
      'hypotension',
      'anticholinergic',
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
    final pubspecVersion = RegExp(
      r'^version:\s*([^\s#]+)',
      multiLine: true,
    ).firstMatch(File('pubspec.yaml').readAsStringSync())?.group(1);
    expect(pubspecVersion, isNotNull);
    expect(
      manifest['version'],
      equals(pubspecVersion),
      reason: 'valence_library.json version must stay aligned with pubspec.yaml',
    );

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

  test('ddi_washout_h (§30.10) and active_metabolite (§30.11) fields satisfy strict contract', () {
    final classIds = <String>{};
    for (final assetPath in ValenceDrugAssets.ddiAssets) {
      final relPath = ValenceDrugAssets.relativePath(assetPath);
      final decoded = jsonDecode(File(relPath).readAsStringSync()) as Map<String, dynamic>;
      for (final c in (decoded['classes'] as List<dynamic>? ?? const [])) {
        final id = (c as Map)['id']?.toString().trim() ?? '';
        if (id.isNotEmpty) classIds.add(id);
      }
    }

    final allDrugsById = <String, Map<dynamic, dynamic>>{};
    var washoutCount = 0;
    var metaboliteCount = 0;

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

        if (m.containsKey('ddi_washout_h') && m['ddi_washout_h'] != null) {
          final w = m['ddi_washout_h'];
          expect(
            w is num && w.toDouble().isFinite && w.toDouble() > 0,
            isTrue,
            reason: '$id in $relPath has invalid ddi_washout_h=$w',
          );
          washoutCount++;
        }

        if (m.containsKey('active_metabolite') && m['active_metabolite'] != null) {
          final am = m['active_metabolite'];
          expect(
            am is Map,
            isTrue,
            reason: '$id in $relPath active_metabolite must be a JSON object',
          );
          final amMap = am as Map;
          final name = amMap['name']?.toString().trim() ?? '';
          expect(name, isNotEmpty, reason: '$id active_metabolite missing name');

          final formFrac = amMap['formation_frac'];
          expect(
            formFrac is num &&
                formFrac.toDouble().isFinite &&
                formFrac.toDouble() > 0 &&
                formFrac.toDouble() <= 1.0,
            isTrue,
            reason: '$id active_metabolite invalid formation_frac=$formFrac',
          );

          final hl = amMap['half_life'];
          expect(
            hl is num && hl.toDouble().isFinite && hl.toDouble() > 0,
            isTrue,
            reason: '$id active_metabolite invalid half_life=$hl',
          );

          final vd = amMap['volume_of_distribution'];
          expect(
            vd is num && vd.toDouble().isFinite && vd.toDouble() > 0,
            isTrue,
            reason: '$id active_metabolite invalid volume_of_distribution=$vd',
          );

          for (final optPositive in ['molecular_weight', 'potency_ratio']) {
            if (amMap.containsKey(optPositive) && amMap[optPositive] != null) {
              final v = amMap[optPositive];
              expect(
                v is num && v.toDouble().isFinite && v.toDouble() > 0,
                isTrue,
                reason: '$id active_metabolite invalid $optPositive=$v',
              );
            }
          }

          if (amMap.containsKey('ddi_class') && amMap['ddi_class'] != null) {
            final metCls = amMap['ddi_class'].toString().trim();
            expect(
              metCls.isNotEmpty && classIds.contains(metCls),
              isTrue,
              reason: '$id active_metabolite unknown ddi_class "$metCls"',
            );
          }

          metaboliteCount++;
        }
      }
    }

    expect(washoutCount, greaterThanOrEqualTo(6));
    expect(metaboliteCount, greaterThanOrEqualTo(5));

    // Spot-check critical clinical washouts (§30.10)
    expect(allDrugsById['journal_fluoxetine']?['ddi_washout_h'], 840.0);
    for (final irrMaoi in [
      'journal_phenelzine',
      'journal_isocarboxazid',
      'journal_deprenyl',
      'journal_rasagiline',
    ]) {
      expect(
        allDrugsById[irrMaoi]?['ddi_washout_h'],
        336.0,
        reason: '$irrMaoi requires 14-day (336h) irreversible MAOI washout',
      );
    }
    expect(allDrugsById['journal_moclobemide']?['ddi_washout_h'], 24.0);

    // Spot-check canonical active metabolite cascades (§30.11)
    expect(
      (allDrugsById['journal_fluoxetine']?['active_metabolite'] as Map?)?['name'],
      'Norfluoxetine',
    );
    expect(
      (allDrugsById['journal_venlafaxine']?['active_metabolite'] as Map?)?['name'],
      'O-Desmethylvenlafaxine',
    );
    expect(
      (allDrugsById['journal_risperidone']?['active_metabolite'] as Map?)?['name'],
      '9-Hydroxyrisperidone',
    );
    expect(
      (allDrugsById['journal_diazepam']?['active_metabolite'] as Map?)?['name'],
      'Nordiazepam',
    );
    expect(
      (allDrugsById['journal_dextromethorphan']?['active_metabolite'] as Map?)?['name'],
      'Dextrorphan',
    );
  });

  test('pharmacology audit invariants hold across drug catalog and DDI rules', () {
    final byId = <String, Map<String, dynamic>>{};
    for (final assetPath in [
      ...ValenceDrugAssets.coreDrugAssets,
      ...ValenceDrugAssets.journalAssetsByGroupId.values,
    ]) {
      final relPath = ValenceDrugAssets.relativePath(assetPath);
      final list = jsonDecode(File(relPath).readAsStringSync()) as List<dynamic>;
      for (final raw in list) {
        final m = Map<String, dynamic>.from(raw as Map);
        byId[m['drug_id'].toString()] = m;
      }
    }

    // #11 Critical unit & tier invariants
    expect((byId['journal_psilocybin']!['dosage_tiers'] as Map)['common'], 10);
    expect((byId['journal_psilocybin_mushrooms']!['dosage_tiers'] as Map)['common'], 1500);
    final clonTiers = byId['journal_clonidine']!['dosage_tiers'] as Map;
    expect(clonTiers['unit'], 'µg');
    expect(clonTiers['common'], 200);
    expect(clonTiers['max_daily'], 600);
    final fent = byId['journal_fentanyl']!;
    expect(((fent['dosage_tiers'] as Map)['routes'] as Map)['transdermal']['unit'], 'µg/h');
    expect((fent['parameters'] as Map)['half_life'], 3.7);
    expect(((fent['route_params'] as Map)['sublingual'] as Map)['half_life'], 3.7);
    expect(((fent['route_params'] as Map)['transdermal'] as Map)['half_life'], 20.0);

    // #16 Distinct parent vs active metabolite half-lives
    expect((byId['journal_venlafaxine']!['parameters'] as Map)['half_life'], 5.0);
    expect((byId['journal_risperidone']!['parameters'] as Map)['half_life'], 6.0);

    // #17 Explicit parent flags & salt equivalence
    expect(byId['hrt_e2']!['is_parent'], isTrue);
    expect(byId['hrt_t']!['is_parent'], isTrue);
    expect(byId['journal_lithium']!['is_parent'], isTrue);
    // Salt/ester & ester-prodrug parents present in the catalog
    for (final parent in [
      'journal_choline', 'journal_haloperidol', 'journal_aripiprazole',
      'journal_gabapentin', 'journal_bromperidol', 'journal_flupentixol',
      'journal_fluphenazine', 'journal_perphenazine', 'journal_clorazepate',
      'journal_propofol', 'journal_phenytoin', 'journal_baclofen',
    ]) {
      expect(byId[parent]!['is_parent'], isTrue, reason: '$parent is a salt/ester parent');
    }
    expect(byId['journal_lithium_carbonate']!['equivalence_factor'], closeTo(0.1879, 1e-4));

    // #18 HRT ester routes cleaned (EV retains oral/sublingual; EB/EC/EN/EU injection only)
    for (final ester in ['hrt_eb', 'hrt_ec', 'hrt_en', 'hrt_eu']) {
      final routes = (byId[ester]!['routes'] as List).map((e) => (e as Map)['route']).toSet();
      expect(routes, equals({'injection'}), reason: '$ester should only expose injection route');
      // Latent oral/sublingual pathways must not survive in route_params/tiers/parameters
      final rp = (byId[ester]!['route_params'] as Map?) ?? const {};
      expect(rp.containsKey('oral'), isFalse, reason: '$ester route_params must not contain oral');
      expect(rp.containsKey('sublingual'), isFalse,
          reason: '$ester route_params must not contain sublingual');
      final tierRoutes =
          ((byId[ester]!['dosage_tiers'] as Map)['routes'] as Map?) ?? const {};
      expect(tierRoutes.keys.toSet(), equals({'injection'}),
          reason: '$ester tiers.routes must be injection only');
      expect((byId[ester]!['parameters'] as Map).containsKey('oral_ka'), isFalse,
          reason: '$ester parameters must not carry oral_* pathway');
    }
    final evRoutes = (byId['hrt_ev']!['routes'] as List).map((e) => (e as Map)['route']).toSet();
    expect(evRoutes, containsAll(['injection', 'oral', 'sublingual']));
    for (final tEster in ['hrt_tc', 'hrt_te', 'hrt_tu']) {
      final routes = (byId[tEster]!['routes'] as List).map((e) => (e as Map)['route']).toSet();
      expect(routes.contains('pellet'), isFalse, reason: '$tEster must not expose pellet route');
      final rp = (byId[tEster]!['route_params'] as Map?) ?? const {};
      expect(rp.containsKey('pellet'), isFalse,
          reason: '$tEster route_params must not contain pellet');
      final tierRoutes =
          ((byId[tEster]!['dosage_tiers'] as Map)['routes'] as Map?) ?? const {};
      expect(tierRoutes.containsKey('pellet'), isFalse,
          reason: '$tEster tiers.routes must not contain pellet');
    }
    // Legitimate pathways retained: EV oral/sublingual, TU oral, testosterone-base pellet
    expect((byId['hrt_ev']!['route_params'] as Map).keys,
        containsAll(['oral', 'sublingual']));
    expect((byId['hrt_tu']!['route_params'] as Map).containsKey('oral'), isTrue);
    expect((byId['hrt_t']!['route_params'] as Map).containsKey('pellet'), isTrue);
    expect((byId['hrt_e2']!['route_params'] as Map).keys,
        containsAll(['oral', 'sublingual']));

    // #10 No unflagged template default ka == 1.4 masquerading as measured PK
    for (final entry in byId.entries) {
      if (entry.key.startsWith('hrt_')) continue;
      if (entry.value['model_type'] == 'tracked_only') continue;
      final params = (entry.value['parameters'] as Map?) ?? const {};
      if (params['ka'] == 1.4) {
        expect(
          entry.value['estimated_pk'],
          isTrue,
          reason: '${entry.key} uses default ka=1.4 and must set estimated_pk: true',
        );
      }
    }

    // #20 Misclassified ddi_class entries cleared or reassigned
    for (final cleared in [
      'journal_benzocaine',
      'journal_oxytocin',
      'journal_orlistat',
      'journal_biotin',
    ]) {
      expect(byId[cleared]!['ddi_class'], isNull, reason: '$cleared should not have wrong ddi_class');
    }
    // Efavirenz is a strong enzyme inducer (primary class, not secondary-only);
    // naloxone is an opioid antagonist, never an opioid agonist class member.
    expect(byId['journal_efavirenz']!['ddi_class'],
        'enzyme_inducing_anticonvulsant');
    expect(byId['journal_naloxone']!['ddi_class'], 'opioid_antagonist');
    expect(byId['journal_reserpine']!['ddi_class'], 'hypotensive_agent');
    expect(byId['journal_tizanidine']!['ddi_class'], 'hypotensive_agent');
    expect(byId['journal_mefloquine']!['ddi_class'], 'qt_prolonging');
    expect(byId['journal_amfepramone']!['ddi_class'], 'stimulant');
    expect(byId['journal_lisdexamfetamine']!['ddi_class'], 'stimulant');

    // #23/#25 Critical new & updated DDI rules
    final allRules = <Map<String, dynamic>>[];
    for (final assetPath in ValenceDrugAssets.ddiAssets) {
      final relPath = ValenceDrugAssets.relativePath(assetPath);
      final decoded = jsonDecode(File(relPath).readAsStringSync()) as Map<String, dynamic>;
      for (final r in (decoded['interactions'] as List<dynamic>)) {
        allRules.add(Map<String, dynamic>.from(r as Map));
      }
    }
    Map<String, dynamic>? findRule(String x, String y) {
      for (final r in allRules) {
        if ((r['a'] == x && r['b'] == y) || (r['a'] == y && r['b'] == x)) return r;
      }
      return null;
    }

    // Narrowed specific rules replace the two over-broad class-wide unsafe rules
    expect(findRule('estrogen', 'lamotrigine')?['severity'], 'unsafe');
    expect(findRule('valproate', 'lamotrigine')?['severity'], 'unsafe');
    expect(findRule('hrt_endocrine', 'mood_stabilizer_anticonvulsant'), isNull,
        reason: 'over-broad hrt x mood_stabilizer rule must stay removed');
    expect(findRule('mood_stabilizer_anticonvulsant', 'mood_stabilizer_anticonvulsant'), isNull,
        reason: 'over-broad mood_stabilizer intra-class rule must stay removed');
    expect(findRule('estrogen', 'mood_stabilizer_anticonvulsant'), isNull);
    expect(findRule('hrt_endocrine', 'lamotrigine'), isNull);
    expect(findRule('ssri', 'lithium')?['severity'], 'caution');
    expect(findRule('ssri', 'sedating_antidepressant')?['severity'], 'caution');
    expect(findRule('ssri', 'antipsychotic')?['mechanism'], 'qt_prolongation');
    expect(findRule('benzodiazepine', 'gabapentinoid')?['severity'], 'unsafe');
    expect(findRule('antipsychotic', 'maoi')?['mechanism'], 'hypotension');
    expect(findRule('mdma_empathogen', 'ssri')?['mechanism'], 'psychedelic_modulation');
  });

  test('residual audit fixes: half-life consistency, missed entries, ddi_class hygiene', () {
    final byId = <String, Map<String, dynamic>>{};
    for (final assetPath in [
      ...ValenceDrugAssets.coreDrugAssets,
      ...ValenceDrugAssets.journalAssetsByGroupId.values,
    ]) {
      final relPath = ValenceDrugAssets.relativePath(assetPath);
      // Engine-deprecated kForm/k_form must not reappear in drug data
      final rawText = File(relPath).readAsStringSync();
      expect(rawText.contains('kForm'), isFalse, reason: '$relPath contains kForm');
      expect(rawText.contains('"k_form"'), isFalse, reason: '$relPath contains k_form');
      final list = jsonDecode(rawText) as List<dynamic>;
      for (final raw in list) {
        final m = Map<String, dynamic>.from(raw as Map);
        byId[m['drug_id'].toString()] = m;
      }
    }
    Set<String> routesOf(String id) =>
        (byId[id]!['routes'] as List).map((e) => (e as Map)['route'].toString()).toSet();

    // Propofol route half-life agrees with parameters
    expect((byId['journal_propofol']!['parameters'] as Map)['half_life'], 4.0);
    expect(((byId['journal_propofol']!['route_params'] as Map)['intravenous'] as Map)['half_life'], 4.0);

    // Elimination half-life is route-independent except absorption-limited
    // apparent half-lives (fentanyl transdermal, progesterone rectal)
    const apparentHalfLife = {'journal_fentanyl:transdermal', 'hrt_p4:rectal'};
    for (final entry in byId.entries) {
      final hl = (entry.value['parameters'] as Map?)?['half_life'];
      if (hl is! num || hl <= 0) continue;
      final rp = (entry.value['route_params'] as Map?) ?? const {};
      rp.forEach((route, v) {
        if (v is Map && v['half_life'] is num) {
          if (apparentHalfLife.contains('${entry.key}:$route')) return;
          expect(v['half_life'], hl,
              reason: '${entry.key} route_params.$route half_life contradicts parameters');
        }
      });
    }

    // Missed-entry route/unit fixes
    expect(routesOf('journal_enflurane'), equals({'inhaled'}));
    expect(routesOf('journal_fluspirilene'), equals({'intramuscular'}));
    expect(byId['journal_fluspirilene']!['zh_name'], '氟司必林');
    expect(routesOf('journal_pipotiazine'), equals({'intramuscular'}));
    expect(routesOf('journal_thiopental'), equals({'intravenous'}));
    for (final id in ['journal_enflurane', 'journal_fluspirilene', 'journal_pipotiazine', 'journal_thiopental']) {
      expect(byId[id]!['estimated_pk'], isTrue, reason: '$id PK must stay flagged estimated');
      expect((byId[id]!['parameters'] as Map)['bioavailability'], 1.0);
    }
    expect(byId['journal_oxytocin']!['dose_unit'], 'IU');
    for (final r in byId['journal_oxytocin']!['routes'] as List) {
      expect((r as Map)['unit'], 'IU');
    }

    // F defaults: tramadol 0.75 is the FDA-label absolute bioavailability;
    // Adderall oral F corrected to the typical ~0.9
    expect((byId['journal_tramadol']!['parameters'] as Map)['bioavailability'], 0.75);
    expect((byId['journal_tramadol']!['parameters'] as Map)['half_life'], 6.3);
    expect((byId['journal_adderall']!['parameters'] as Map)['bioavailability'], 0.9);
    expect(((byId['journal_adderall']!['route_params'] as Map)['oral'] as Map)['bioavailability'], 0.9);

    // Dedicated estrogen/lamotrigine/valproate classes
    int countClass(String cls) => byId.values.where((d) => d['ddi_class'] == cls).length;
    expect(countClass('estrogen'), 6);
    expect(countClass('lamotrigine'), 1);
    expect(countClass('valproate'), 2);
    expect(countClass('hrt_endocrine'), 13);
    expect(countClass('mood_stabilizer_anticonvulsant'), 11);
    expect(countClass('enzyme_inducing_anticonvulsant'), 9);
    expect(countClass('enzyme_inducer_moderate'), 6);
    expect(countClass('nsaid'), 4);
    expect(countClass('pde5_inhibitor'), 2);
    expect(countClass('disulfiram'), 1);
    expect(byId['hrt_t']!['ddi_class'], 'hrt_endocrine');
    expect(byId['journal_valpromide']!['ddi_class'], 'valproate');

    // TCA moved out of ssri; non-opioid-agonists cleared from opioid
    for (final tca in [
      'journal_amitriptyline', 'journal_clomipramine', 'journal_imipramine',
      'journal_nortriptyline', 'journal_trimipramine', 'journal_desipramine',
    ]) {
      expect(byId[tca]!['ddi_class'], 'sedating_antidepressant', reason: '$tca is a TCA, not SSRI');
    }
    for (final cleared in [
      'journal_noscapine', 'journal_sinomenine', 'journal_trimebutine',
    ]) {
      expect(byId[cleared]!['ddi_class'], isNull, reason: '$cleared must not be opioid class');
    }
    // Tianeptine is a mu-opioid agonist despite its antidepressant marketing
    expect(byId['journal_tianeptine']!['ddi_class'], 'opioid');

    // ddi_class_status: only 'none_confirmed', mutually exclusive with ddi_class.
    // Absence of both fields means "not yet reviewed", never "confirmed none".
    var noneConfirmed = 0;
    var unreviewed = 0;
    for (final entry in byId.entries) {
      final status = entry.value['ddi_class_status'];
      if (status != null) {
        expect(status, 'none_confirmed', reason: '${entry.key} invalid ddi_class_status');
        expect(entry.value['ddi_class'], isNull,
            reason: '${entry.key} cannot have both ddi_class and none_confirmed');
        noneConfirmed++;
      } else if (entry.value['ddi_class'] == null) {
        unreviewed++;
      }
    }
    expect(noneConfirmed, greaterThanOrEqualTo(30));
    // Round-4/5 review classified every entry: no entry lacks both a primary
    // ddi_class and none_confirmed.
    expect(unreviewed, equals(0),
        reason: 'every entry must have a primary class or none_confirmed');
    expect(byId['journal_efavirenz']!['ddi_class'],
        'enzyme_inducing_anticonvulsant');
    expect(byId['journal_aspirin']!['ddi_class'], 'nsaid');
    expect(byId['journal_oxytocin']!['ddi_class_status'], 'none_confirmed');
  });

  test('tiers absence markers, alias_of, secondary classes, rifampin/SJW', () {
    final byId = <String, Map<String, dynamic>>{};
    for (final assetPath in [
      ...ValenceDrugAssets.coreDrugAssets,
      ...ValenceDrugAssets.journalAssetsByGroupId.values,
    ]) {
      final relPath = ValenceDrugAssets.relativePath(assetPath);
      final list = jsonDecode(File(relPath).readAsStringSync()) as List<dynamic>;
      for (final raw in list) {
        final m = Map<String, dynamic>.from(raw as Map);
        byId[m['drug_id'].toString()] = m;
      }
    }
    expect(byId.length, equals(588));

    const validTiersNotApplicable = {
      'inhaled_mac',
      'topical_local',
      'local_infiltration',
      'local_route_dependent',
      'ophthalmic_topical',
      'plant_variable',
      'metabolite_no_dosing',
      'precursor_no_dosing',
      'research_no_dosing',
      'combination_no_dosing',
    };
    var tiered = 0;
    var markedAbsent = 0;
    for (final entry in byId.entries) {
      final d = entry.value;
      if (d['dosage_tiers'] != null) {
        tiered++;
        expect(d['tiers_not_applicable'], isNull,
            reason: '${entry.key} has tiers and tiers_not_applicable');
        expect(d['tiers_status'], isNull,
            reason: '${entry.key} has tiers and tiers_status');
      } else {
        // No tiers must be an explicit reviewed state, never unreviewed.
        final na = d['tiers_not_applicable']?.toString();
        final status = d['tiers_status']?.toString();
        expect(
          (na != null && validTiersNotApplicable.contains(na)) ||
              status == 'no_verifiable_data',
          isTrue,
          reason: '${entry.key} lacks tiers and a valid absence marker '
              '(tiers_not_applicable=$na, tiers_status=$status)',
        );
        expect((d['tiers_note']?.toString().trim() ?? ''), isNotEmpty,
            reason: '${entry.key} absence marker needs a tiers_note');
        markedAbsent++;
      }
      // alias_of target must exist and not itself be an alias
      final aliasOf = d['alias_of']?.toString();
      if (aliasOf != null) {
        expect(byId.containsKey(aliasOf), isTrue,
            reason: '${entry.key} alias_of missing target $aliasOf');
        expect(byId[aliasOf]!['alias_of'], isNull,
            reason: '${entry.key} alias_of chain via $aliasOf');
      }
      // secondary classes: no duplicates, not equal to primary
      final secondary = (d['secondary_ddi_classes'] as List?) ?? const [];
      expect(secondary.toSet().length, equals(secondary.length),
          reason: '${entry.key} duplicate secondary_ddi_classes');
      expect(secondary.contains(d['ddi_class']), isFalse,
          reason: '${entry.key} secondary repeats primary ddi_class');
    }
    expect(tiered + markedAbsent, equals(588));
    expect(markedAbsent, equals(24));

    // Same-substance duplicates canonicalise to the generic/INN entry
    expect(byId['journal_noopept']!['alias_of'], 'journal_omberacetam');
    expect(byId['journal_centrophenoxine']!['alias_of'],
        'journal_meclofenoxate');
    expect(byId['journal_propoxyphene']!['alias_of'],
        'journal_dextropropoxyphene');

    // Ayahuasca tiers are declared as mg DMT equivalent
    expect(byId['journal_ayahuasca']!['dose_unit'], 'mg DMT');
    expect(
        (byId['journal_ayahuasca']!['dosage_tiers'] as Map)['common'], 35);
    expect(byId['journal_coca']!['tiers_not_applicable'], 'plant_variable');
    expect(byId['journal_desflurane']!['tiers_not_applicable'],
        'inhaled_mac');

    // Enzyme inducers: rifampin primary, St John's wort dual mechanism.
    // Class id enzyme_inducing_anticonvulsant is a retained legacy name.
    expect(byId['journal_rifampin']!['ddi_class'],
        'enzyme_inducing_anticonvulsant');
    expect(byId['journal_st_johns_wort']!['ddi_class'], 'serotonergic_supplement');
    expect(byId['journal_st_johns_wort']!['secondary_ddi_classes'],
        contains('enzyme_inducing_anticonvulsant'));
  });

  test('round-5 pharmacology, DDI self-containment, and SPL insert anti-corruption guards', () {
    final byId = <String, Map<String, dynamic>>{};
    for (final assetPath in [
      ...ValenceDrugAssets.coreDrugAssets,
      ...ValenceDrugAssets.journalAssetsByGroupId.values,
    ]) {
      final relPath = ValenceDrugAssets.relativePath(assetPath);
      final list = jsonDecode(File(relPath).readAsStringSync()) as List<dynamic>;
      for (final raw in list) {
        final m = Map<String, dynamic>.from(raw as Map);
        byId[m['drug_id'].toString()] = m;
      }
    }

    // 1. base.json must be 100% self-contained (zero references to journal-only classes)
    final baseJson =
        jsonDecode(File('assets/data/ddi/base.json').readAsStringSync())
            as Map<String, dynamic>;
    final jourJson =
        jsonDecode(File('assets/data/ddi/journal.json').readAsStringSync())
            as Map<String, dynamic>;
    final baseClassIds = {
      for (final c in baseJson['classes'] as List<dynamic>)
        (c as Map)['id'].toString(),
    };
    expect(baseClassIds.length, equals(37));
    expect((jourJson['classes'] as List<dynamic>).length, equals(13));
    for (final raw in baseJson['interactions'] as List<dynamic>) {
      final r = raw as Map<String, dynamic>;
      expect(
        baseClassIds.contains(r['a']) && baseClassIds.contains(r['b']),
        isTrue,
        reason: 'base.json interaction ${r['a']} x ${r['b']} references journal-only class',
      );
    }

    // 2. dose_weighted: true is restricted strictly to cns_sedation (§30.8),
    //    and zero internal Round-4 notes or bogus cocaethylene/Xyrem citations remain.
    for (final doc in [baseJson, jourJson]) {
      for (final raw in doc['interactions'] as List<dynamic>) {
        final r = raw as Map<String, dynamic>;
        final pair = {r['a'].toString(), r['b'].toString()};
        if (r['mechanism'] != 'cns_sedation') {
          expect(
            r['dose_weighted'],
            isFalse,
            reason: '${r['a']} x ${r['b']} (${r['mechanism']}) must not set dose_weighted: true',
          );
        }
        for (final lk in ['zh_cn', 'zh_tw', 'en', 'ja']) {
          final txt = r[lk].toString();
          expect(txt.contains('第四轮'), isFalse, reason: '${r['a']}x${r['b']} $lk leaked note');
          expect(txt.contains('第四輪'), isFalse, reason: '${r['a']}x${r['b']} $lk leaked note');
          expect(txt.contains('Round-4'), isFalse, reason: '${r['a']}x${r['b']} $lk leaked note');
          expect(txt.contains('第4ラウンド'), isFalse, reason: '${r['a']}x${r['b']} $lk leaked note');
        }
        for (final s in (r['sources'] as List<dynamic>).map((e) => e.toString())) {
          if (!pair.contains('alcohol_ghb')) {
            expect(s.contains('Xyrem'), isFalse,
                reason: '${r['a']}x${r['b']} wrongly cites Xyrem');
          }
          if (!pair.contains('stimulant')) {
            expect(s.toLowerCase().contains('cocaethylene'), isFalse,
                reason: '${r['a']}x${r['b']} wrongly cites cocaethylene');
          }
        }
      }
    }

    // 3. Key Round-5 quantitative PK/PD & DDI fixes
    expect((byId['journal_lithium']!['parameters'] as Map)['equivalence_factor'], closeTo(0.1879, 1e-4));
    expect(byId['journal_lithium_carbonate']!['category'], 'Other');
    expect((byId['journal_lithium_carbonate']!['parameters'] as Map)['molar_stoichiometry'], 2.0);
    expect(byId['journal_lisdexamfetamine']!['molecular_weight'], closeTo(455.59, 0.02));
    expect((byId['journal_lisdexamfetamine']!['parameters'] as Map)['equivalence_factor'], closeTo(0.2968, 1e-4));
    expect((byId['journal_vyvanse']!['parameters'] as Map)['equivalence_factor'], closeTo(0.2968, 1e-4));
    expect(byId['journal_blonanserin']!['vd_basis'], 'VdF');
    expect((byId['journal_blonanserin']!['parameters'] as Map)['bioavailability'], 0.05);
    expect((byId['journal_bupropion']!['active_metabolite'] as Map)['presystemic'], isTrue);
    expect((byId['journal_venlafaxine']!['active_metabolite'] as Map)['presystemic'], isTrue);
    expect((byId['journal_dextromethorphan']!['active_metabolite'] as Map)['presystemic'], isTrue);
    expect((byId['journal_clomipramine']!['active_metabolite'] as Map)['name'], 'N-Desmethylclomipramine');
    expect((byId['journal_oxytocin']!['parameters'] as Map)['iu_potency_mg_per_iu'], closeTo(0.00167, 1e-5));
    for (final w in ['journal_furazolidone', 'journal_safinamide', 'journal_disulfiram', 'journal_reserpine']) {
      expect(byId[w]!['ddi_washout_h'], 336.0, reason: '$w missing 336h washout');
    }
    expect(((byId['hrt_tu']!['dosage_tiers'] as Map)['routes'] as Map)['injection']['scope'], 'single');
    expect(((byId['hrt_tu']!['dosage_tiers'] as Map)['routes'] as Map)['oral']['scope'], 'daily');
    expect(((byId['hrt_ev']!['dosage_tiers'] as Map)['routes'] as Map)['injection']['scope'], 'single');
    expect(((byId['hrt_ev']!['dosage_tiers'] as Map)['routes'] as Map)['oral']['scope'], 'daily');
    expect(((byId['hrt_mpa']!['dosage_tiers'] as Map)['routes'] as Map)['injection']['scope'], 'single');
    expect(((byId['hrt_t']!['dosage_tiers'] as Map)['routes'] as Map)['pellet']['scope'], 'single');

    // 4. Anti-corruption guard on package inserts: forbid homeopathic, veterinary,
    //    sunscreen, deodorant, hand-sanitizer, and facial-serum SPL pollution.
    final forbiddenInsertRx = RegExp(
      r'\b(homeopathic|hpus|\bsuis\b|remedy makers|kavault|prascend|zoletil|'
      r'spf\s*30|antiperspirant|deodorant|hand sanitizer|lebody lab|'
      r'estradiol vaginal cream)\b',
      caseSensitive: false,
    );
    for (final entry in ValenceDrugAssets.insertAssetsByShard.entries) {
      final relPath = ValenceDrugAssets.relativePath(entry.value);
      final shard =
          jsonDecode(File(relPath).readAsStringSync()) as Map<String, dynamic>;
      shard.forEach((id, rec) {
        final blob = jsonEncode(rec);
        expect(
          forbiddenInsertRx.hasMatch(blob),
          isFalse,
          reason: 'Corrupted DailyMed SPL text detected in insert "$id" ($relPath)',
        );
      });
    }
  });

  test('P0-P2 extended pharmacology fields (§30.15-§30.18) obey strict schema invariants', () {
    const validPathways = {
      'CYP3A4',
      'CYP2D6',
      'CYP2C19',
      'CYP2C9',
      'CYP1A2',
      'CYP2B6',
      'CYP2E1',
      'UGT1A4',
      'UGT2B7',
      'P_GP',
      'BCRP',
      'MAO_A',
      'MAO_B',
      'CES1',
      'ALDH2',
    };
    const validRoles = {'substrate', 'inhibitor', 'inducer'};
    const validSubTiers = {
      'substrate',
      'moderate_sensitive',
      'sensitive',
      'narrow_ti',
    };
    const validPerpTiers = {'weak', 'moderate', 'strong'};
    const validReceptorClasses = {
      'psychedelic_5ht2a',
      'mu_opioid',
      'catecholamine_stimulant',
      'serotonergic_releaser',
      'gaba',
      'nmda_antagonist',
      'cannabinoid_cb1',
      'adenosine',
      'nicotinic',
      'alpha2_agonist',
      'beta_blocker',
      'alpha2_delta',
      'unknown',
    };

    var cypCount = 0;
    var satCount = 0;
    var sleepCount = 0;

    for (final assetPath in [
      ...ValenceDrugAssets.coreDrugAssets,
      ...ValenceDrugAssets.journalAssetsByGroupId.values,
    ]) {
      final relPath = ValenceDrugAssets.relativePath(assetPath);
      final list = jsonDecode(File(relPath).readAsStringSync()) as List<dynamic>;
      for (final raw in list) {
        final m = raw as Map<dynamic, dynamic>;
        final id = m['drug_id'].toString();

        if (m['meal_lag_scale'] != null) {
          final v = (m['meal_lag_scale'] as num).toDouble();
          expect(v, inInclusiveRange(0.0, 5.0), reason: '$id meal_lag_scale');
        }

        if (m['release_profile'] != null) {
          final rp = m['release_profile'] as Map<dynamic, dynamic>;
          final phases = rp['phases'] as List<dynamic>;
          expect(phases, isNotEmpty, reason: '$id release_profile.phases');
          var sum = 0.0;
          for (final p in phases) {
            final pm = p as Map<dynamic, dynamic>;
            sum += (pm['fraction'] as num).toDouble();
          }
          expect(sum, closeTo(1.0, 0.02), reason: '$id release_profile sum');
        }

        if (m['saturable_kinetics'] != null) {
          satCount++;
          final sk = m['saturable_kinetics'] as Map<dynamic, dynamic>;
          expect(
            {'elimination', 'activation'}.contains(sk['mode']),
            isTrue,
            reason: '$id saturable_kinetics.mode',
          );
          expect((sk['vmax_mg_h_kg'] as num).toDouble(), greaterThan(0));
          expect((sk['km_mg_l'] as num).toDouble(), greaterThan(0));
        }

        if (m['cyp_roles'] != null) {
          cypCount++;
          final roles = m['cyp_roles'] as List<dynamic>;
          expect(roles, isNotEmpty);
          var nonProdrugFmSum = 0.0;
          for (final r in roles) {
            final rm = r as Map<dynamic, dynamic>;
            expect(
              validPathways.contains(rm['pathway']),
              isTrue,
              reason: '$id cyp_roles pathway=${rm['pathway']}',
            );
            final role = rm['role'].toString();
            expect(validRoles.contains(role), isTrue);
            final tier = rm['tier'].toString();
            if (role == 'substrate') {
              expect(validSubTiers.contains(tier), isTrue, reason: '$id $tier');
              if (rm['fm'] != null) {
                final fm = (rm['fm'] as num).toDouble();
                expect(fm, greaterThan(0.0));
                expect(fm, lessThanOrEqualTo(1.0));
                if (rm['prodrug_activation'] != true) {
                  nonProdrugFmSum += fm;
                }
              }
            } else {
              expect(
                validPerpTiers.contains(tier),
                isTrue,
                reason: '$id $tier',
              );
            }
          }
          expect(
            nonProdrugFmSum,
            lessThanOrEqualTo(1.0001),
            reason: '$id non-prodrug substrate fm sum exceeds 1.0',
          );
        }

        if (m['tolerance_model'] != null) {
          final tm = m['tolerance_model'] as Map<dynamic, dynamic>;
          if (tm['receptor_class'] != null) {
            expect(
              validReceptorClasses.contains(tm['receptor_class']),
              isTrue,
              reason: '$id tolerance_model.receptor_class',
            );
          }
        }

        if (m['sleep_pharmacology'] != null) {
          sleepCount++;
          final sp = m['sleep_pharmacology'] as Map<dynamic, dynamic>;
          if (sp['adenosine_blockade'] != null) {
            expect(
              (sp['adenosine_blockade'] as num).toDouble(),
              inInclusiveRange(0.0, 1.0),
            );
          }
        }
      }
    }

    expect(cypCount, greaterThanOrEqualTo(12));
    expect(satCount, greaterThanOrEqualTo(1));
    expect(sleepCount, greaterThanOrEqualTo(5));
  });
}
