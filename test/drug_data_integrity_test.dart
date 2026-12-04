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
    expect(classIds.contains('lithium'), isTrue);
    expect(classIds.contains('antipsychotic'), isTrue);
    expect(interactions, isNotEmpty);
    for (final r in interactions) {
      final a = r['a']?.toString() ?? '';
      final b = r['b']?.toString() ?? '';
      expect(classIds.contains(a), isTrue, reason: 'Unknown DDI class "$a"');
      expect(classIds.contains(b), isTrue, reason: 'Unknown DDI class "$b"');
      expect(a, isNot(equals(b)));
    }

    // Every non-empty ddi_class referenced by any drug dataset must exist
    for (final assetPath in [
      ...ValenceDrugAssets.coreDrugAssets,
      ...ValenceDrugAssets.journalAssetsByGroupId.values,
    ]) {
      final relPath = ValenceDrugAssets.relativePath(assetPath);
      final list = jsonDecode(File(relPath).readAsStringSync()) as List<dynamic>;
      for (final raw in list) {
        final m = raw as Map<dynamic, dynamic>;
        final cls = m['ddi_class']?.toString().trim() ?? '';
        if (cls.isNotEmpty) {
          expect(
            classIds.contains(cls),
            isTrue,
            reason: 'Unknown ddi_class "$cls" on ${m['drug_id']} in $relPath',
          );
        }
      }
    }

    // Spot-check psychiatric clinical safety metadata
    final psychList = jsonDecode(
      File(
        ValenceDrugAssets.relativePath(ValenceDrugAssets.journalPrescription),
      ).readAsStringSync(),
    ) as List<dynamic>;
    final byId = {
      for (final item in psychList)
        (item as Map)['drug_id']?.toString() ?? '': item,
    };
    expect(byId['journal_lithium']?['ddi_class'], 'lithium');
    expect(byId['journal_risperidone']?['ddi_class'], 'antipsychotic');
    expect(byId['journal_carbamazepin']?['ddi_class'], isNull);
    expect(byId['journal_carbamazepin']?['pd_mode'], 'occupancy');
  });

  test('all 2,970 drugs satisfy canonical model_type, routes, and PK parameter bounds', () {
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

    // Verify all DDI interactions have valid severities and 4-locale summaries
    for (final assetPath in ValenceDrugAssets.ddiAssets) {
      final relPath = ValenceDrugAssets.relativePath(assetPath);
      final decoded = jsonDecode(File(relPath).readAsStringSync()) as Map<String, dynamic>;
      for (final raw in (decoded['interactions'] as List<dynamic>? ?? const [])) {
        final r = raw as Map<dynamic, dynamic>;
        final sev = r['severity']?.toString() ?? '';
        expect(validSeverities.contains(sev), isTrue, reason: 'Invalid severity "$sev" in $relPath');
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
}
