/// Pont vers un ordinateur du réseau de la maison : l'adresse, le port et le jeton du petit
/// récepteur (`tool/recevoir_diagnostic.py`) auquel Atelier dépose ses fichiers de dépannage.
library;

import 'dart:convert';

/// Port que le récepteur écoute par défaut.
const defaultBridgePort = 8765;

/// Taille maximale d'un fichier déposé ; le récepteur la refuse aussi.
const maxBridgeBytes = 25 * 1024 * 1024;

/// Adresse IPv4 d'un réseau privé (10.x, 172.16 à 31.x, 192.168.x) : jamais Internet.
bool isPrivateAddress(String pHost) {
  final vParts = pHost.trim().split('.');
  if (vParts.length != 4) {
    return false;
  }
  final vNumbers = <int>[];
  for (final vPart in vParts) {
    final vNumber = int.tryParse(vPart);
    if (vNumber == null || vNumber < 0 || vNumber > 255 || vPart != '$vNumber') {
      return false;
    }
    vNumbers.add(vNumber);
  }

  return vNumbers[0] == 10 ||
      (vNumbers[0] == 172 && vNumbers[1] >= 16 && vNumbers[1] <= 31) ||
      (vNumbers[0] == 192 && vNumbers[1] == 168);
}

class PcBridge {
  const PcBridge({this.host = '', this.port = defaultBridgePort, this.token = ''});

  final String host;
  final int port;
  final String token;

  /// Prêt à servir : une adresse du réseau de la maison, un port valide et un jeton.
  bool get isValid =>
      isPrivateAddress(host) && port >= 1024 && port <= 65535 && token.trim().length >= 8;

  PcBridge copyWith({String? host, int? port, String? token}) =>
      PcBridge(host: host ?? this.host, port: port ?? this.port, token: token ?? this.token);
}

String pcBridgeJson(PcBridge pBridge) => const JsonEncoder.withIndent(
  '  ',
).convert({'version': 1, 'host': pBridge.host, 'port': pBridge.port, 'token': pBridge.token});

/// Relit le fichier ; un fichier abîmé redonne un pont vide.
PcBridge parsePcBridge(String pText) {
  try {
    final vDecoded = jsonDecode(pText);
    if (vDecoded is! Map<String, Object?>) {
      return const PcBridge();
    }
    final vHost = vDecoded['host'];
    final vPort = vDecoded['port'];
    final vToken = vDecoded['token'];

    return PcBridge(
      host: vHost is String ? vHost : '',
      port: vPort is int ? vPort : defaultBridgePort,
      token: vToken is String ? vToken : '',
    );
  } on FormatException {
    return const PcBridge();
  }
}

/// Un fichier à déposer.
class PackFile {
  const PackFile(this.name, this.text);

  final String name;
  final String text;
}

/// Fichiers de l'appli envoyés tels quels, s'ils existent : les chantiers, les réglages, le stock de
/// l'atelier et le journal des plantages. Jamais `pont-pc.json` : le jeton ne part pas.
const packFileNames = ['chantiers.json', 'reglages.json', 'atelier.json', 'plantages.txt'];

String _day(DateTime pAt) =>
    '${pAt.year}${pAt.month.toString().padLeft(2, '0')}${pAt.day.toString().padLeft(2, '0')}';

/// Fichiers du dépôt, nommés avec la date pour ne rien écraser d'un jour à l'autre. [pFiles] donne
/// le texte de chaque fichier présent, sous son nom ; un fichier vide ou inconnu n'est pas envoyé.
List<PackFile> buildPack({required DateTime pNow, required Map<String, String> pFiles}) {
  final vDay = _day(pNow);

  return [
    for (final vName in packFileNames)
      if (pFiles[vName] case final String vText when vText.isNotEmpty)
        PackFile(_dated(vName, vDay), vText),
  ];
}

String _dated(String pName, String pDay) {
  final vDot = pName.lastIndexOf('.');

  return '${pName.substring(0, vDot)}-$pDay${pName.substring(vDot)}';
}
