import 'dart:convert';

import 'package:atelier/logic/chantier_exchange.dart';
import 'package:atelier/logic/expenses.dart';
import 'package:atelier/logic/room_shopping.dart';
import 'package:atelier/logic/shopping.dart';
import 'package:atelier/logic/worksite.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/rooms.dart';

String _home(List<Map<String, Object?>> pExpenses, {String pSource = 'home', int pVersion = 1}) =>
    jsonEncode({
      'format': 'chantier-depenses',
      'version': pVersion,
      'source': pSource,
      'expenses': pExpenses,
    });

void main() {
  const vOwn = Expense(id: '17', label: 'Colle', amount: 12.5, date: '2026-11-10');
  const vFromHome = Expense(
    id: 'home:1',
    label: 'Salon : Parquet',
    amount: 600,
    date: '2026-11-20',
  );

  test('l\'export garde les dépenses saisies ici et le budget prévu', () {
    final vJson =
        jsonDecode(chantierExportJson([vOwn, vFromHome], 900, DateTime(2026, 11, 29, 21)))
            as Map<String, dynamic>;

    expect(vJson['format'], 'chantier-depenses');
    expect(vJson['source'], 'atelier');
    expect(vJson['planned'], 900);
    expect(vJson['expenses'], [
      {'id': '17', 'date': '2026-11-10', 'label': 'Colle', 'amount': 12.5},
    ]);
  });

  test('l\'export joint les achats par pièce, avec des identifiants stables', () {
    final vWorksite = Worksite(
      id: 'maison',
      name: 'Maison',
      rooms: [rectangleRoom()],
      prices: const {'parquetPacks': 30.5},
    );
    String export() => chantierExportJson(
      const [],
      0,
      DateTime(2026, 11, 29),
      pShopping: shoppingByRoom(vWorksite),
      pLabel: (pItem) => 'Article ${pItem.name}',
    );
    final vShopping = (jsonDecode(export()) as Map<String, dynamic>)['shopping'] as List;
    final vRoom = vShopping.single as Map<String, dynamic>;
    final vLines = vRoom['lines'] as List;
    final vPacks = vLines.cast<Map<String, dynamic>>().firstWhere(
      (pLine) => pLine['id'] == 'atelier:Salon:parquetPacks',
    );

    expect(vRoom['room'], 'Salon');
    expect(vPacks['label'], 'Article parquetPacks');
    expect(vPacks['unitPrice'], 30.5);
    expect(vPacks['quantity'], greaterThan(0));
    expect(export(), export());
  });

  test('sans achats, l\'export n\'a pas de clé shopping', () {
    final vJson =
        jsonDecode(chantierExportJson(const [], 0, DateTime(2026, 11, 29))) as Map<String, dynamic>;

    expect(vJson.containsKey('shopping'), isFalse);
  });

  test('les dépenses de Home reçoivent la pièce devant le libellé', () {
    final vParsed = parseChantierExpenses(
      _home([
        {
          'id': 'home:1',
          'date': '2026-11-20',
          'room': 'Salon',
          'label': ' Parquet ',
          'amount': 600,
        },
        {'id': '2', 'date': '2026-11-21', 'label': 'Vis', 'amount': 6},
        {'id': 'home:3', 'date': '2026-11-22', 'room': ' ', 'label': 'Colle', 'amount': 8},
      ]),
    )!;

    expect([for (final vExpense in vParsed) vExpense.id], ['home:1', 'home:2', 'home:3']);
    expect([for (final vExpense in vParsed) vExpense.label], ['Salon : Parquet', 'Vis', 'Colle']);
    expect(vParsed.first.amount, 600);
  });

  test('ce qui n\'est pas un échange de Home est refusé', () {
    expect(parseChantierExpenses('pas du json'), isNull);
    expect(parseChantierExpenses('[]'), isNull);
    expect(parseChantierExpenses(_home([], pSource: 'atelier')), isNull);
    expect(parseChantierExpenses(_home([], pVersion: 2)), isNull);
    expect(parseChantierExpenses('{"format":"autre","version":1,"source":"home"}'), isNull);
    expect(
      parseChantierExpenses(
        '{"format":"chantier-depenses","version":1,"source":"home","expenses":3}',
      ),
      isNull,
    );
  });

  test('les lignes invalides sont ignorées une à une', () {
    final vParsed = parseChantierExpenses(
      _home([
        {'id': 'ok', 'date': '2026-11-10', 'label': 'ok', 'amount': 1},
        {'date': '2026-11-10', 'label': 'sans id', 'amount': 1},
        {'id': '', 'date': '2026-11-10', 'label': 'id vide', 'amount': 1},
        {'id': 'd', 'date': 'x', 'label': 'date', 'amount': 1},
        {'id': 'l', 'date': '2026-11-10', 'label': ' ', 'amount': 1},
        {'id': 'z', 'date': '2026-11-10', 'label': 'nul', 'amount': 0},
        {'id': 't', 'date': '2026-11-10', 'label': 'texte', 'amount': '5'},
        {'id': 'n', 'date': '2026-11-10', 'label': 'négatif', 'amount': -2},
      ]),
    )!;

    expect([for (final vExpense in vParsed) vExpense.label], ['ok']);
  });

  test('la reprise ne double jamais une dépense', () {
    final vIncoming = [
      vFromHome,
      const Expense(id: 'home:2', label: 'Vis', amount: 6, date: '2026-11-22'),
    ];

    final vFirst = mergeExpenses([vOwn], vIncoming);
    expect(vFirst.added, 2);
    expect(vFirst.expenses.length, 3);

    final vSecond = mergeExpenses(vFirst.expenses, vIncoming);
    expect(vSecond.added, 0);
    expect(identical(vSecond.expenses, vFirst.expenses), isTrue);
  });

  test('un aller-retour ne renvoie pas à Home ce qui vient de Home', () {
    final vMerged = mergeExpenses([vOwn], [vFromHome]).expenses;
    final vBack =
        jsonDecode(chantierExportJson(vMerged, 0, DateTime(2026, 11, 29)))['expenses'] as List;

    expect(vBack.map((pRow) => (pRow as Map)['id']), ['17']);
  });
}
