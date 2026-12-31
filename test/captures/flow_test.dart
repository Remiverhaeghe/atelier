@Tags(['captures'])
library;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'captures_test.dart' show capture, capturesDone, loadFonts, openApp;
import 'flow_crawler.dart';

/// Parcours de l'appli sur le chantier de démonstration : chaque écran atteint est photographié et
/// son lien avec l'écran d'où l'on vient est noté dans `png/flow.json`, pour dessiner le parcours.
void main() {
  setUpAll(loadFonts);

  testWidgets(
    'parcours de l\'appli sur le chantier de démonstration',
    timeout: const Timeout(Duration(minutes: 25)),
    (pTester) async {
      pTester.platformDispatcher.localeTestValue = const Locale('fr');
      pTester.platformDispatcher.localesTestValue = const [Locale('fr')];
      addTearDown(pTester.platformDispatcher.clearLocaleTestValue);
      addTearDown(pTester.platformDispatcher.clearLocalesTestValue);
      await openApp(pTester);

      await crawlScreens(pTester, capture, pMaxDepth: 4);
      // Remis avant le contrôle des variables de dessin, fait avant les addTearDown
      capturesDone();
    },
  );
}
