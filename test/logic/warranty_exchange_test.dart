import 'dart:convert';

import 'package:atelier/logic/warranties.dart';
import 'package:atelier/logic/warranty_exchange.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  String file(List<Object?> pItems, {String pSource = 'jalon'}) =>
      jsonEncode({'format': 'jalon-echeances', 'version': 1, 'source': pSource, 'items': pItems});

  test('les garanties de Jalon deviennent des garanties du chantier', () {
    var vNext = 0;
    final vAdded = warrantiesFromJalon(
      file([
        {
          'id': 'jalon:1',
          'family': 'warranty',
          'name': 'Lave-linge',
          'purchased': '2025-02-03',
          'warrantyMonths': 24,
        },
        {
          'id': 'jalon:2',
          'family': 'warranty',
          'name': 'Chaudière',
          'purchased': '2024-10-01',
          'warrantyMonths': 24,
        },
        {'id': 'jalon:3', 'family': 'upkeep', 'name': 'Ramonage', 'everyMonths': 12},
        {'id': 'jalon:4', 'family': 'warranty', 'name': 'Sans date', 'warrantyMonths': 24},
        'rien',
      ]),
      const [
        Warranty(id: 'a', label: 'chaudière', kind: WarrantyKind.biennial, start: '2024-10-01'),
      ],
      () => 'n${vNext++}',
    )!;

    expect(vAdded, hasLength(1));
    expect(vAdded.single.label, 'Lave-linge');
    expect(vAdded.single.duration, 24);
    expect(vAdded.single.end, DateTime(2027, 2, 3));
    expect(vAdded.single.id, 'n0');
  });

  test('un autre fichier ou un export d\'Atelier lui-même est refusé', () {
    expect(warrantiesFromJalon('{', const [], () => 'x'), isNull);
    expect(warrantiesFromJalon('{"format": "autre"}', const [], () => 'x'), isNull);
    expect(warrantiesFromJalon(file(const [], pSource: 'atelier'), const [], () => 'x'), isNull);
    expect(warrantiesFromJalon(file(const []), const [], () => 'x'), isEmpty);
  });
}
