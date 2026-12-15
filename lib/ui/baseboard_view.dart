import 'package:flutter/material.dart';

import '../l10n/gen/app_localizations.dart';
import '../logic/bar_cutting.dart';
import '../logic/baseboard.dart';
import '../logic/baseboard_bars.dart';
import '../logic/room.dart';
import '../logic/units.dart';
import 'dialogs.dart';
import 'parquet_view.dart';
import 'plan_unit.dart';
import 'room_measure_picker.dart' show lengthText, unitName;
import 'room_plan.dart';
import 'theme.dart';
import 'bars_diagram.dart';
import 'cut_diagram.dart';

/// Texte d'une coupe de bout de plinthe.
String cutLabel(AppLocalizations pText, EndCut pCut) {
  final vBase = switch (pCut.kind) {
    EndCutKind.square => pText.cutSquare,
    EndCutKind.insideMiter => pText.cutInside(formatAngle(pCut.sawAngleDeg)),
    EndCutKind.outsideMiter => pText.cutOutside(formatAngle(pCut.sawAngleDeg)),
    EndCutKind.scarf => pText.cutScarf,
  };

  // Moins d'un dixième de degré, la marge n'apprend rien à celui qui règle la scie
  return pCut.marginDeg < 0.1 ? vBase : '$vBase (${pText.cutMargin(formatAngle(pCut.marginDeg))})';
}

String fixingLabel(AppLocalizations pText, BaseboardFixing pFixing) => switch (pFixing) {
  BaseboardFixing.glued => pText.fixingGlued,
  BaseboardFixing.nailed => pText.fixingNailed,
  BaseboardFixing.clips => pText.fixingClips,
};

String offcutLabel(AppLocalizations pText, int pOffcutMm, FieldUnit pUnit) => pOffcutMm == 0
    ? pText.barNoOffcut
    : pOffcutMm >= reusableOffcutMm
    ? pText.barOffcutReusable(lengthText(pText, pOffcutMm, pUnit))
    : pText.barOffcut(lengthText(pText, pOffcutMm, pUnit));

/// Plinthes de la pièce : réglages, fournitures et liste des coupes à cocher.
class BaseboardView extends StatefulWidget {
  const BaseboardView({super.key, required this.room, required this.onChanged});

  final Room room;
  final ValueChanged<Room> onChanged;

  @override
  State<BaseboardView> createState() => _BaseboardViewState();
}

class _BaseboardViewState extends State<BaseboardView> {
  /// Morceau touché, surligné et numéroté sur le plan.
  int? _highlight;

  Room get _room => widget.room;

  void _update(BaseboardSettings pSettings) =>
      widget.onChanged(_room.copyWith(baseboard: pSettings, cutPieces: const []));

  void _toggle(int pIndex, bool pCut) {
    final vCut = {..._room.cutPieces};
    pCut ? vCut.add(pIndex) : vCut.remove(pIndex);
    widget.onChanged(_room.copyWith(cutPieces: vCut.toList()..sort()));
  }

  @override
  Widget build(BuildContext context) {
    final vText = AppLocalizations.of(context);
    final vUnit = PlanUnit.of(context);
    final vTheme = Theme.of(context);
    if (_room.walls.isEmpty) {
      return Center(
        child: Padding(padding: const EdgeInsets.all(24), child: Text(vText.baseboardNeedsWalls)),
      );
    }
    final vSettings = _room.baseboard;
    final vPieces = baseboardPieces(_room, vSettings);
    final vNeeds = fixingNeeds(vPieces, vSettings);
    final vBars = planBaseboardBars(vPieces, vSettings);
    final vTotal = vPieces.fold<int>(0, (pSum, pPiece) => pSum + pPiece.lengthMm);
    final vDone = _room.cutPieces.where((pIndex) => pIndex < vPieces.length).length;
    // Le morceau touché, ou à défaut le prochain à couper, se repère sur le plan
    final vNext = [
      for (var vIndex = 0; vIndex < vPieces.length; vIndex++)
        if (!_room.cutPieces.contains(vIndex)) vIndex,
    ];
    final vShown = _highlight != null && _highlight! < vPieces.length
        ? _highlight
        : (vNext.isEmpty ? null : vNext.first);

    return ListView(
      padding: const EdgeInsets.only(bottom: 96),
      children: [
        Card(
          margin: const EdgeInsets.fromLTRB(16, 16, 16, 8),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(vText.resultsTitle, style: vTheme.textTheme.titleMedium),
                BigFigure(vText.bars(vBars.bars.length)),
                IconLine(
                  AtelierIcons.length,
                  vText.baseboardSummary(vPieces.length, formatDecimal(vTotal / 1000)),
                ),
                if (vBars.tooLong.isNotEmpty)
                  IconLine(
                    AtelierIcons.warning,
                    vText.tooLongPieces(vBars.tooLong.length),
                    color: vTheme.colorScheme.error,
                  ),
                if (vSettings.fixing == BaseboardFixing.glued)
                  IconLine(AtelierIcons.cartridges, vText.cartridges(vNeeds.cartridges))
                else
                  IconLine(AtelierIcons.nails, vText.fixingPoints(vNeeds.points)),
              ],
            ),
          ),
        ),
        _NextCut(
          pieces: vPieces,
          bars: vBars,
          done: _room.cutPieces,
          onCut: (pIndex) {
            setState(() => _highlight = pIndex);
            _toggle(pIndex, true);
          },
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Column(
            children: [
              DropdownButtonFormField<BaseboardFixing>(
                initialValue: vSettings.fixing,
                decoration: InputDecoration(labelText: vText.fixing),
                items: [
                  for (final vFixing in BaseboardFixing.values)
                    DropdownMenuItem(value: vFixing, child: Text(fixingLabel(vText, vFixing))),
                ],
                onChanged: (pFixing) => _update(vSettings.copyWith(fixing: pFixing)),
              ),
              NumberField(
                label: vText.barLength,
                initial: formatCentimetres(vSettings.barLengthMm),
                parse: parseCentimetres,
                onValue: (pValue) => _update(vSettings.copyWith(barLengthMm: pValue)),
              ),
              NumberField(
                label: vText.baseboardThickness,
                initial: '${vSettings.thicknessMm}',
                parse: parseWhole,
                onValue: (pValue) => _update(vSettings.copyWith(thicknessMm: pValue)),
              ),
              SwitchListTile(
                key: const ValueKey('straight-joints'),
                contentPadding: EdgeInsets.zero,
                title: Text(vText.straightJoints),
                subtitle: Text(vText.straightJointsHelp),
                value: vSettings.straightJoints,
                onChanged: (pOn) => _update(vSettings.copyWith(straightJoints: pOn)),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(vText.fewestBars),
                subtitle: Text(vText.fewestBarsHelp),
                value: vSettings.fewestBars,
                onChanged: (pOn) => _update(vSettings.copyWith(fewestBars: pOn)),
              ),
              NumberField(
                label: vText.kerf,
                initial: '${vSettings.kerfMm}',
                parse: parseWhole,
                onValue: (pValue) => _update(vSettings.copyWith(kerfMm: pValue)),
              ),
              if (vSettings.fixing == BaseboardFixing.glued)
                NumberField(
                  key: const ValueKey('glue'),
                  label: vText.glueMetres,
                  initial: formatDecimal(vSettings.glueMetresPerCartridge),
                  parse: parseDecimal,
                  onValue: (pValue) => _update(vSettings.copyWith(glueMetresPerCartridge: pValue)),
                )
              else
                NumberField(
                  key: const ValueKey('spacing'),
                  label: vText.fixingSpacing,
                  initial: formatCentimetres(vSettings.fixingSpacingMm),
                  parse: parseCentimetres,
                  onValue: (pValue) => _update(vSettings.copyWith(fixingSpacingMm: pValue)),
                ),
            ],
          ),
        ),
        ListTile(title: Text(vText.barsTitle, style: vTheme.textTheme.titleMedium)),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: BarsDiagram(
            plan: vBars,
            labels: [for (final vPiece in vPieces) lengthInUnit(vPiece.lengthMm, vUnit)],
          ),
        ),
        for (var vBar = 0; vBar < vBars.bars.length; vBar++)
          ListTile(
            dense: true,
            title: Text(
              vText.barLine(
                vBar + 1,
                '${[for (final vIndex in vBars.bars[vBar].pieceIndexes) lengthInUnit(vPieces[vIndex].lengthMm, vUnit)].join(' + ')} ${unitName(vText, vUnit)}',
              ),
            ),
            subtitle: Text(offcutLabel(vText, vBars.bars[vBar].offcutMm(vBars.kerfMm), vUnit)),
          ),
        Padding(
          padding: const EdgeInsets.all(16),
          child: RoomPlan(
            room: _room,
            highlightWall: vShown == null ? null : vPieces[vShown].wallNumber - 1,
            pieces: [
              for (final vPiece in vPieces)
                PlanPiece(
                  wallIndex: vPiece.wallNumber - 1,
                  fromMm: vPiece.startMm,
                  toMm: vPiece.startMm + vPiece.lengthMm,
                  angleAtStart: vPiece.startCut.kind != EndCutKind.square,
                  angleAtEnd: vPiece.endCut.kind != EndCutKind.square,
                ),
            ],
            highlightPiece: vShown,
          ),
        ),
        ListTile(
          title: Text(vText.cutProgress(vDone, vPieces.length)),
          subtitle: Text(
            '${vText.baseboardHelp}\n${vText.planPiecesHelp}\n${vText.cutDiagramHelp}',
          ),
        ),
        for (var vIndex = 0; vIndex < vPieces.length; vIndex++)
          CheckboxListTile(
            value: _room.cutPieces.contains(vIndex),
            onChanged: (pValue) {
              setState(() => _highlight = vIndex);
              _toggle(vIndex, pValue ?? false);
            },
            title: Text(
              vText.pieceNumbered(
                vIndex + 1,
                vText.pieceTitle(
                  vPieces[vIndex].wallNumber,
                  lengthText(vText, vPieces[vIndex].lengthMm, vUnit),
                ),
              ),
            ),
            subtitle: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  [
                    vText.pieceCuts(
                      cutLabel(vText, vPieces[vIndex].startCut),
                      cutLabel(vText, vPieces[vIndex].endCut),
                    ),
                    if (vBars.barOf(vIndex) != null) vText.pieceInBar(vBars.barOf(vIndex)!),
                  ].join('\n'),
                ),
                const SizedBox(height: 6),
                CutDiagram(piece: vPieces[vIndex]),
              ],
            ),
          ),
      ],
    );
  }
}

/// La seule pièce à couper maintenant : longueur, deux coupes, dessin et un bouton.
class _NextCut extends StatelessWidget {
  const _NextCut({
    required this.pieces,
    required this.bars,
    required this.done,
    required this.onCut,
  });

  final List<BaseboardPiece> pieces;
  final BarPlan bars;
  final List<int> done;
  final ValueChanged<int> onCut;

  @override
  Widget build(BuildContext context) {
    final vText = AppLocalizations.of(context);
    final vTheme = Theme.of(context);
    final vUnit = PlanUnit.of(context);
    final vNext = bars.cutOrder(pieces.length).where((pIndex) => !done.contains(pIndex));
    final vBar = vNext.isEmpty ? null : bars.barOf(vNext.first);

    return Card(
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 8),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: vNext.isEmpty
            ? IconLine(Icons.check_circle_outline, vText.allCutDone)
            : Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(vText.nextCutTitle, style: vTheme.textTheme.titleMedium),
                  BigFigure(lengthText(vText, pieces[vNext.first].lengthMm, vUnit)),
                  if (vBar != null) Text(vText.nextCutBar(vBar, bars.remainingInBar(vBar, done))),
                  if (vBar != null)
                    Text(offcutLabel(vText, bars.bars[vBar - 1].offcutMm(bars.kerfMm), vUnit)),
                  Text(
                    vText.pieceCuts(
                      cutLabel(vText, pieces[vNext.first].startCut),
                      cutLabel(vText, pieces[vNext.first].endCut),
                    ),
                  ),
                  const SizedBox(height: 8),
                  CutDiagram(piece: pieces[vNext.first]),
                  const SizedBox(height: 8),
                  FilledButton.icon(
                    onPressed: () => onCut(vNext.first),
                    icon: const Icon(Icons.content_cut),
                    label: Text(vText.nextCutDone),
                  ),
                ],
              ),
      ),
    );
  }
}
