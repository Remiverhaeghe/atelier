import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';

import '../l10n/gen/app_localizations.dart';
import '../logic/pc_bridge.dart';
import '../net/pc_link.dart';
import '../storage/pc_bridge_store.dart';

/// « Tout envoyer au PC » : les chantiers, les réglages, le stock de l'atelier et le journal des
/// plantages se déposent par le Wi-Fi de la maison, sans passer par le partage. Rien ne part sans
/// un appui, et uniquement vers une adresse du réseau privé.
class PcBridgeSection extends StatefulWidget {
  const PcBridgeSection({super.key, required this.folder, this.bridge, this.link, this.clock});

  /// Dossier des données de l'appli, où se trouvent les fichiers à déposer.
  final Directory folder;
  final PcBridgeStore? bridge;
  final PcLink? link;
  final DateTime Function()? clock;

  @override
  State<PcBridgeSection> createState() => _PcBridgeSectionState();
}

class _PcBridgeSectionState extends State<PcBridgeSection> {
  late final PcBridgeStore _bridge =
      widget.bridge ?? FilePcBridgeStore(File('${widget.folder.path}/pont-pc.json'));
  late final PcLink _link = widget.link ?? HttpPcLink();

  Future<Map<String, String>> _read() async {
    final rFiles = <String, String>{};
    for (final vName in packFileNames) {
      final vFile = File('${widget.folder.path}/$vName');
      if (await vFile.exists()) {
        rFiles[vName] = await vFile.readAsString();
      }
    }

    return rFiles;
  }

  /// Pont prêt à servir : celui du réglage, ou celui que l'on saisit à l'instant. Null si on renonce.
  Future<PcBridge?> _ready() async {
    final vBridge = await _bridge.load();
    if (vBridge.isValid) {
      return vBridge;
    }

    return _configure(vBridge);
  }

  Future<PcBridge?> _configure(PcBridge pCurrent) async {
    if (!mounted) {
      return null;
    }
    final vNew = await showDialog<PcBridge>(
      context: context,
      builder: (_) => _BridgeDialog(initial: pCurrent),
    );
    if (vNew != null) {
      await _bridge.save(vNew);
    }

    return vNew;
  }

  Future<void> _sendAll() async {
    final vText = AppLocalizations.of(context);
    final vMessenger = ScaffoldMessenger.of(context);
    final vBridge = await _ready();
    if (vBridge == null) {
      return;
    }
    final vPack = buildPack(pNow: (widget.clock ?? DateTime.now)(), pFiles: await _read());
    var vDone = 0;
    try {
      for (final vFile in vPack) {
        await _link.send(vBridge, vFile.name, utf8.encode(vFile.text));
        vDone++;
      }
      vMessenger.showSnackBar(SnackBar(content: Text(vText.pcBridgeAllSent(vDone))));
    } on PcLinkException catch (pError) {
      vMessenger.showSnackBar(SnackBar(content: Text(vText.pcBridgeFailed(pError.reason))));
    }
  }

  @override
  Widget build(BuildContext context) {
    final vText = AppLocalizations.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(vText.pcBridgeTitle, style: Theme.of(context).textTheme.titleMedium),
        Text(vText.pcBridgeHint),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          children: [
            FilledButton.icon(
              key: const Key('pc-send-all'),
              onPressed: _sendAll,
              icon: const Icon(Icons.drive_folder_upload_outlined),
              label: Text(vText.pcBridgeSendAll),
            ),
            TextButton(
              key: const Key('pc-settings'),
              onPressed: () async => _configure(await _bridge.load()),
              child: Text(vText.pcBridgeSettings),
            ),
          ],
        ),
      ],
    );
  }
}

class _BridgeDialog extends StatefulWidget {
  const _BridgeDialog({required this.initial});

  final PcBridge initial;

  @override
  State<_BridgeDialog> createState() => _BridgeDialogState();
}

class _BridgeDialogState extends State<_BridgeDialog> {
  late final _host = TextEditingController(text: widget.initial.host);
  late final _port = TextEditingController(text: '${widget.initial.port}');
  late final _token = TextEditingController(text: widget.initial.token);

  @override
  void dispose() {
    _host.dispose();
    _port.dispose();
    _token.dispose();
    super.dispose();
  }

  PcBridge get _value => PcBridge(
    host: _host.text.trim(),
    port: int.tryParse(_port.text.trim()) ?? 0,
    token: _token.text.trim(),
  );

  @override
  Widget build(BuildContext context) {
    final vText = AppLocalizations.of(context);

    return AlertDialog(
      title: Text(vText.pcBridgeTitle),
      content: ListenableBuilder(
        listenable: Listenable.merge([_host, _port, _token]),
        builder: (pContext, _) => Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              key: const Key('pc-host'),
              controller: _host,
              decoration: InputDecoration(labelText: vText.pcBridgeHost),
              keyboardType: TextInputType.number,
            ),
            TextField(
              key: const Key('pc-port'),
              controller: _port,
              decoration: InputDecoration(labelText: vText.pcBridgePort),
              keyboardType: TextInputType.number,
            ),
            TextField(
              key: const Key('pc-token'),
              controller: _token,
              decoration: InputDecoration(labelText: vText.pcBridgeToken),
              obscureText: true,
            ),
            if (!_value.isValid) ...[
              const SizedBox(height: 8),
              Text(vText.pcBridgeInvalid, style: Theme.of(pContext).textTheme.bodySmall),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: Text(vText.cancel)),
        ListenableBuilder(
          listenable: Listenable.merge([_host, _port, _token]),
          builder: (pContext, _) => FilledButton(
            key: const Key('pc-save'),
            onPressed: _value.isValid ? () => Navigator.pop(pContext, _value) : null,
            child: Text(vText.pcBridgeSave),
          ),
        ),
      ],
    );
  }
}
