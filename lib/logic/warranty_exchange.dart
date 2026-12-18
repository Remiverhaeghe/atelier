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

/// Garanties d'un fichier `jalon-echeances` venu de Jalon : chacune devient une garantie du
/// chantier, à la durée donnée. Une garantie déjà présente (même nom, même jour d'achat) n'est pas
/// doublée ; les entretiens qui reviennent ne sont pas des garanties et restent dans Jalon. Null
/// quand ce n'est pas un fichier d'échéances, ou quand c'est un export d'Atelier lui-même.
List<Warranty>? warrantiesFromJalon(
  String pText,
  List<Warranty> pExisting,
  String Function() pNewId,
) {
  final Object? vRoot;
  try {
    vRoot = jsonDecode(pText);
  } on FormatException {
    return null;
  }
  if (vRoot is! Map<String, Object?> ||
      vRoot['format'] != 'jalon-echeances' ||
      vRoot['version'] != 1 ||
      vRoot['source'] == 'atelier') {
    return null;
  }
  final vKnown = {
    for (final vWarranty in pExisting) '${vWarranty.label.trim().toLowerCase()}|${vWarranty.start}',
  };
  final rAdded = <Warranty>[];
  final vItems = vRoot['items'];
  for (final vItem in vItems is List<Object?> ? vItems : const <Object?>[]) {
    if (vItem is! Map<String, Object?> || vItem['family'] != 'warranty') {
      continue;
    }
    final vName = vItem['name'];
    final vMonths = vItem['warrantyMonths'];
    final vBought = vItem['purchased'];
    final vDate = vBought is String ? DateTime.tryParse(vBought) : null;
    if (vName is! String ||
        vName.trim().isEmpty ||
        vMonths is! int ||
        vMonths <= 0 ||
        vDate == null) {
      continue;
    }
    final vStart = _day(vDate);
    if (!vKnown.add('${vName.trim().toLowerCase()}|$vStart')) {
      continue;
    }
    rAdded.add(
      Warranty(
        id: pNewId(),
        label: vName.trim(),
        kind: WarrantyKind.custom,
        start: vStart,
        months: vMonths,
      ),
    );
  }

  return rAdded;
}

String _day(DateTime pDate) =>
    '${pDate.year.toString().padLeft(4, '0')}-${pDate.month.toString().padLeft(2, '0')}-'
    '${pDate.day.toString().padLeft(2, '0')}';
