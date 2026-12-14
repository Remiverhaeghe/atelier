import 'package:atelier/logic/pc_bridge.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('seules les adresses du réseau privé sont acceptées', () {
    for (final vHost in ['192.168.1.20', '10.0.0.5', '172.16.0.1', '172.31.255.1']) {
      expect(isPrivateAddress(vHost), isTrue, reason: vHost);
    }
    for (final vHost in ['8.8.8.8', '172.32.0.1', '192.169.1.1', 'exemple.fr', '192.168.1', '']) {
      expect(isPrivateAddress(vHost), isFalse, reason: vHost);
    }
  });

  test('le pont exige une adresse privée, un port valide et un jeton de 8 caractères', () {
    const vGood = PcBridge(host: '192.168.1.20', token: 'abcdefgh');

    expect(vGood.isValid, isTrue);
    expect(vGood.copyWith(host: '8.8.8.8').isValid, isFalse);
    expect(vGood.copyWith(port: 80).isValid, isFalse);
    expect(vGood.copyWith(token: 'court').isValid, isFalse);
  });

  test('le réglage se relit, un fichier abîmé redonne un pont vide', () {
    const vBridge = PcBridge(host: '192.168.1.20', port: 9000, token: 'abcdefgh');
    final vBack = parsePcBridge(pcBridgeJson(vBridge));

    expect((vBack.host, vBack.port, vBack.token), ('192.168.1.20', 9000, 'abcdefgh'));
    expect(parsePcBridge('pas du json').host, '');
    expect(parsePcBridge('[1]').token, '');
  });

  test('le dépôt est daté, ignore les fichiers vides et inconnus, jamais le jeton', () {
    final vFiles = buildPack(
      pNow: DateTime(2026, 12, 7, 14),
      pFiles: {
        'chantiers.json': '{}',
        'plantages.txt': '',
        'reglages.json': '{"a":1}',
        'pont-pc.json': 'secret',
      },
    );

    expect(vFiles.map((pFile) => pFile.name), [
      'chantiers-20261207.json',
      'reglages-20261207.json',
    ]);
    expect(packFileNames, isNot(contains('pont-pc.json')));
  });
}
