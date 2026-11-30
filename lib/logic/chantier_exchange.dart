/// Échange des dépenses de chantier avec l'appli Home (format décrit dans `docs/echange-chantier.md`).
library;

import 'dart:convert';

import 'expenses.dart';
import 'room_shopping.dart';
import 'shopping.dart';

const chantierFormat = 'chantier-depenses';

/// Préfixe des identifiants de dépenses venues de Home : elles ne repartent jamais vers Home.
const homeIdPrefix = 'home:';

final _dateForm = RegExp(r'^\d{4}-\d{2}-\d{2}$');

/// Fichier d'échange : les dépenses saisies ici (pas celles reprises de Home) et le budget prévu.
///
/// [pShopping] ajoute les achats de chaque pièce (`shopping`) avec le nom donné par [pLabel] ;
/// l'identifiant d'une ligne est `atelier:<pièce>:<article>`, stable d'un envoi à l'autre pour que
/// Home ne la double pas.
String chantierExportJson(
  List<Expense> pExpenses,
  double pPlanned,
  DateTime pNow, {
  List<RoomShopping> pShopping = const [],
  String Function(ShoppingItem pItem)? pLabel,
}) => const JsonEncoder.withIndent('  ').convert({
      'format': chantierFormat,
      'version': 1,
      'source': 'atelier',
      'exportedAt': pNow.toIso8601String(),
      'planned': pPlanned,
      if (pShopping.isNotEmpty)
        'shopping': [
          for (final vRoom in pShopping)
            {
              'room': vRoom.room.name,
              'lines': [
                for (final vLine in vRoom.lines)
                  {
                    'id': 'atelier:${vRoom.room.name}:${vLine.item.name}',
                    'label': pLabel == null ? vLine.item.name : pLabel(vLine.item),
                    'quantity': vLine.quantity,
                    if (vLine.unitPrice != null) 'unitPrice': vLine.unitPrice,
                  },
              ],
            },
        ],
      'expenses': [
        for (final vExpense in pExpenses)
          if (!vExpense.id.startsWith(homeIdPrefix))
            {
              'id': vExpense.id,
              'date': vExpense.date,
              'label': vExpense.label,
              'amount': vExpense.amount,
            },
      ],
    });

/// Dépenses d'un fichier de Home ; null si ce n'est pas un échange de chantier de version 1.
///
/// Une ligne invalide est ignorée seule. Une pièce nommée passe devant le libellé
/// (« Salon : Parquet ») puisqu'ici une dépense n'a pas de pièce.
List<Expense>? parseChantierExpenses(String pText) {
  final Object? vDecoded;
  try {
    vDecoded = jsonDecode(pText);
  } on FormatException {
    return null;
  }
  if (vDecoded is! Map<String, Object?> ||
      vDecoded['format'] != chantierFormat ||
      vDecoded['version'] != 1 ||
      vDecoded['source'] != 'home' ||
      vDecoded['expenses'] is! List<Object?>) {
    return null;
  }
  final rExpenses = <Expense>[];
  for (final vRaw in vDecoded['expenses']! as List<Object?>) {
    if (vRaw is! Map<String, Object?>) {
      continue;
    }
    final vId = vRaw['id'];
    final vDate = vRaw['date'];
    final vLabel = vRaw['label'];
    final vAmount = vRaw['amount'];
    final vRoom = vRaw['room'];
    if (vId is! String ||
        vId.isEmpty ||
        vDate is! String ||
        !_dateForm.hasMatch(vDate) ||
        vLabel is! String ||
        vLabel.trim().isEmpty ||
        vAmount is! num ||
        vAmount <= 0) {
      continue;
    }
    final vTitle = vLabel.trim();
    final vRoomName = vRoom is String ? vRoom.trim() : '';
    rExpenses.add(
      Expense(
        id: vId.startsWith(homeIdPrefix) ? vId : '$homeIdPrefix$vId',
        label: vRoomName.isEmpty ? vTitle : '$vRoomName : $vTitle',
        amount: vAmount.toDouble(),
        date: vDate,
      ),
    );
  }

  return rExpenses;
}

/// Ajoute les dépenses pas encore connues (par identifiant) ; reprendre deux fois ne double rien.
({List<Expense> expenses, int added}) mergeExpenses(List<Expense> pKnown, List<Expense> pIncoming) {
  final vIds = {for (final vExpense in pKnown) vExpense.id};
  final vNew = <Expense>[];
  for (final vExpense in pIncoming) {
    if (vIds.add(vExpense.id)) {
      vNew.add(vExpense);
    }
  }

  return (expenses: vNew.isEmpty ? pKnown : [...pKnown, ...vNew], added: vNew.length);
}
