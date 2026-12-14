/// Garanties au format d'échange `jalon-echeances` (voir docs/echange-jalon.md), pour que Jalon
/// les suive sans ressaisie.
library;

import 'dart:convert';

import 'warranties.dart';

/// Écrit les garanties de [pWarranties] ; une garantie sans durée ou sans date lisible est écartée.
String warrantiesExportJson(List<Warranty> pWarranties, DateTime pNow) {
  final vItems = <Map<String, Object>>[];
  for (final vWarranty in pWarranties) {
    final vStart = DateTime.tryParse(vWarranty.start);
    if (vStart == null || vWarranty.duration <= 0 || vWarranty.label.trim().isEmpty) {
      continue;
    }
    vItems.add({
      'id': 'atelier:${vWarranty.id}',
      'family': 'warranty',
      'name': vWarranty.label,
      'purchased': _day(vStart),
      'warrantyMonths': vWarranty.duration,
    });
  }

  return const JsonEncoder.withIndent('  ').convert({
    'format': 'jalon-echeances',
    'version': 1,
    'source': 'atelier',
    'exportedAt': _day(pNow),
    'items': vItems,
  });
}

String _day(DateTime pDate) =>
    '${pDate.year.toString().padLeft(4, '0')}-${pDate.month.toString().padLeft(2, '0')}-'
    '${pDate.day.toString().padLeft(2, '0')}';
