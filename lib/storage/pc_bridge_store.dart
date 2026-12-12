import 'dart:io';

import '../logic/pc_bridge.dart';

/// Réglage du pont vers le PC, gardé hors des chantiers et de leurs sauvegardes.
abstract class PcBridgeStore {
  Future<PcBridge> load();

  Future<void> save(PcBridge pBridge);
}

class MemoryPcBridgeStore implements PcBridgeStore {
  MemoryPcBridgeStore([this.saved = const PcBridge()]);

  PcBridge saved;

  @override
  Future<PcBridge> load() async => saved;

  @override
  Future<void> save(PcBridge pBridge) async => saved = pBridge;
}

/// Fichier `pont-pc.json`, écrit sans risque de fichier à moitié écrit.
class FilePcBridgeStore implements PcBridgeStore {
  FilePcBridgeStore(this.file);

  final File file;

  @override
  Future<PcBridge> load() async =>
      await file.exists() ? parsePcBridge(await file.readAsString()) : const PcBridge();

  @override
  Future<void> save(PcBridge pBridge) async {
    final vTemp = File('${file.path}.tmp');
    await vTemp.writeAsString(pcBridgeJson(pBridge), flush: true);
    await vTemp.rename(file.path);
  }
}
