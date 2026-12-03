import 'dart:convert';

import 'package:atelier/logic/expenses.dart';
import 'package:atelier/logic/worksite.dart';
import 'package:atelier/ui/expenses_section.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/localized.dart';

void main() {
  const vFile =
      '{"format":"chantier-depenses","version":1,"source":"home","expenses":['
      '{"id":"home:1","date":"2026-11-20","room":"Salon","label":"Parquet","amount":600}]}';

  Future<void> show(
    WidgetTester pTester,
    Worksite Function() pGet,
    void Function(Worksite) pSet, {
    String? pPicked,
    void Function(String, String)? pSaved,
  }) => pTester.pumpWidget(
    localized(
      Scaffold(
        body: ListView(
          children: [
            ExpensesSection(
              worksite: pGet(),
              planned: 900,
              onChanged: pSet,
              pickFile: () async => pPicked,
              saveFile: (pName, pContent) async => pSaved?.call(pName, pContent),
              now: () => DateTime(2026, 11, 29, 21),
            ),
          ],
        ),
      ),
    ),
  );

  testWidgets('les dépenses de Home sont reprises une seule fois', (pTester) async {
    tallScreen(pTester);
    var vWorksite = const Worksite(id: 'w', name: 'Maison');
    await show(pTester, () => vWorksite, (pValue) => vWorksite = pValue, pPicked: vFile);

    await pTester.tap(find.byKey(const Key('expense-import-home')));
    await pTester.pumpAndSettle();
    expect(find.text('1 dépense reprise de Home.'), findsOneWidget);
    expect(vWorksite.expenses.single.id, 'home:1');
    expect(vWorksite.expenses.single.label, 'Salon : Parquet');

    await show(pTester, () => vWorksite, (pValue) => vWorksite = pValue, pPicked: vFile);
    await pTester.tap(find.byKey(const Key('expense-import-home')));
    await pTester.pumpAndSettle();
    expect(find.text('Aucune nouvelle dépense.'), findsOneWidget);
    expect(vWorksite.expenses.length, 1);
  });

  testWidgets('un autre fichier est refusé, une annulation ne dit rien', (pTester) async {
    tallScreen(pTester);
    var vWorksite = const Worksite(id: 'w', name: 'Maison');
    await show(pTester, () => vWorksite, (pValue) => vWorksite = pValue, pPicked: '{"x":1}');
    await pTester.tap(find.byKey(const Key('expense-import-home')));
    await pTester.pumpAndSettle();
    expect(find.textContaining('n\'est pas un échange'), findsOneWidget);
    expect(vWorksite.expenses, isEmpty);

    await show(pTester, () => vWorksite, (pValue) => vWorksite = pValue);
    ScaffoldMessenger.of(pTester.element(find.byType(ExpensesSection))).clearSnackBars();
    await pTester.pumpAndSettle();
    await pTester.tap(find.byKey(const Key('expense-import-home')));
    await pTester.pumpAndSettle();
    expect(find.textContaining('Aucune nouvelle'), findsNothing);
    expect(find.textContaining('reprise'), findsNothing);
  });

  testWidgets('l\'envoi donne le fichier pour Home', (pTester) async {
    tallScreen(pTester);
    var vWorksite = const Worksite(
      id: 'w',
      name: 'Maison',
      expenses: [Expense(id: '17', label: 'Colle', amount: 12.5, date: '2026-11-10')],
    );
    String? vName;
    String? vContent;
    await show(
      pTester,
      () => vWorksite,
      (pValue) => vWorksite = pValue,
      pSaved: (pName, pContent) {
        vName = pName;
        vContent = pContent;
      },
    );

    await pTester.tap(find.byKey(const Key('expense-export-home')));
    await pTester.pumpAndSettle();

    expect(vName, 'atelier-chantier.json');
    final vJson = jsonDecode(vContent!) as Map<String, dynamic>;
    expect(vJson['planned'], 900);
    expect((vJson['expenses'] as List).single['label'], 'Colle');
  });
}
