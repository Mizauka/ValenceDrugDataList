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
}
