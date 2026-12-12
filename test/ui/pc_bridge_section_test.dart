import 'dart:convert';
import 'dart:io';

import 'package:atelier/logic/pc_bridge.dart';
import 'package:atelier/storage/pc_bridge_store.dart';
import 'package:atelier/ui/pc_bridge_section.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/fake_pc_link.dart';
import '../support/localized.dart';

void main() {
  late Directory vFolder;

  setUp(() {
    vFolder = Directory.systemTemp.createTempSync('atelier_pont');
    File('${vFolder.path}/chantiers.json').writeAsStringSync('{"chantiers":[]}');
    File('${vFolder.path}/plantages.txt').writeAsStringSync('boom');
    File('${vFolder.path}/pont-pc.json').writeAsStringSync('{"token":"secretsecret"}');
  });
  tearDown(() => vFolder.deleteSync(recursive: true));

  Widget section(FakePcLink pLink, PcBridgeStore pStore) => localized(
    PcBridgeSection(
      folder: vFolder,
      bridge: pStore,
      link: pLink,
      clock: () => DateTime(2026, 12, 7, 14),
    ),
  );

  Future<void> waitFor(WidgetTester pTester, bool Function() pDone) async {
    for (var vTry = 0; vTry < 30 && !pDone(); vTry++) {
      await pTester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 40)));
      await pTester.pump();
    }
  }

  testWidgets('Tout envoyer dépose les fichiers présents, sans le jeton', (pTester) async {
    final vLink = FakePcLink();
    await pTester.pumpWidget(
      section(
        vLink,
        MemoryPcBridgeStore(const PcBridge(host: '192.168.1.20', token: 'abcdefgh')),
      ),
    );

    await pTester.tap(find.byKey(const Key('pc-send-all')));
    await waitFor(pTester, () => vLink.sent.length >= 2);

    expect(vLink.sent.map((pSent) => pSent.$2), ['chantiers-20261207.json', 'plantages-20261207.txt']);
    expect(vLink.sent.any((pSent) => utf8.decode(pSent.$3).contains('secretsecret')), isFalse);
    expect(find.text('2 fichiers déposés sur le PC.'), findsOneWidget);
  });

  testWidgets('un refus du PC s\'affiche', (pTester) async {
    final vLink = FakePcLink()..failWith = 'jeton refusé par le récepteur';
    await pTester.pumpWidget(
      section(
        vLink,
        MemoryPcBridgeStore(const PcBridge(host: '192.168.1.20', token: 'abcdefgh')),
      ),
    );

    await pTester.tap(find.byKey(const Key('pc-send-all')));
    await waitFor(pTester, () => find.textContaining('Dépôt impossible').evaluate().isNotEmpty);

    expect(find.text('Dépôt impossible : jeton refusé par le récepteur.'), findsOneWidget);
  });

  testWidgets('sans réglage valide, l\'appli demande le PC avant d\'envoyer', (pTester) async {
    final vLink = FakePcLink();
    final vStore = MemoryPcBridgeStore();
    await pTester.pumpWidget(section(vLink, vStore));

    await pTester.tap(find.byKey(const Key('pc-send-all')));
    await waitFor(pTester, () => find.byKey(const Key('pc-save')).evaluate().isNotEmpty);

    expect(pTester.widget<FilledButton>(find.byKey(const Key('pc-save'))).onPressed, isNull);

    await pTester.enterText(find.byKey(const Key('pc-host')), '192.168.1.20');
    await pTester.enterText(find.byKey(const Key('pc-token')), 'abcdefgh');
    await pTester.pump();
    await pTester.tap(find.byKey(const Key('pc-save')));
    await waitFor(pTester, () => vLink.sent.isNotEmpty);

    expect(vStore.saved.host, '192.168.1.20');
    expect(vLink.sent, isNotEmpty);
  });
}
