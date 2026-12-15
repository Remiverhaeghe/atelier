/// Plinthes rangées dans des barres, et ordre dans lequel on les coupe.
library;

import 'bar_cutting.dart';
import 'baseboard.dart';
import 'room.dart';
import 'worksite.dart';

/// Barres à acheter pour [pPieces], onglets et trait de scie compris.
BarPlan planBaseboardBars(List<BaseboardPiece> pPieces, BaseboardSettings pSettings) => planBars(
  [for (final vPiece in pPieces) vPiece.lengthMm],
  pSettings.barLengthMm,
  pSettings.kerfMm,
  pStock: [for (final vPiece in pPieces) vPiece.stockMm(pSettings.thicknessMm)],
);

/// La coupe à faire maintenant et ce qui l'entoure dans sa barre.
class NextBaseboardCut {
  const NextBaseboardCut({
    required this.index,
    required this.piece,
    required this.bar,
    required this.leftInBar,
    required this.offcutMm,
  });

  /// Rang du morceau dans la liste des plinthes.
  final int index;
  final BaseboardPiece piece;

  /// Numéro de la barre (à partir de 1) ; null si le morceau n'entre dans aucune barre.
  final int? bar;

  /// Morceaux de la barre pas encore coupés, celui-ci en premier.
  final List<BaseboardPiece> leftInBar;

  /// Chute de la barre une fois tous ses morceaux coupés.
  final int offcutMm;
}

/// Prochain morceau à couper, barre après barre ; null quand tout est coupé.
NextBaseboardCut? nextBaseboardCut(Room pRoom) {
  final vPieces = baseboardPieces(pRoom, pRoom.baseboard);
  final vBars = planBaseboardBars(vPieces, pRoom.baseboard);
  final vIndex = vBars
      .cutOrder(vPieces.length)
      .where((pIndex) => !pRoom.cutPieces.contains(pIndex))
      .firstOrNull;
  if (vIndex == null) {
    return null;
  }
  final vBar = vBars.barOf(vIndex);
  final vLeft = vBar == null
      ? [vPieces[vIndex]]
      : [
          for (final vOther in vBars.bars[vBar - 1].pieceIndexes)
            if (!pRoom.cutPieces.contains(vOther)) vPieces[vOther],
        ];

  return NextBaseboardCut(
    index: vIndex,
    piece: vPieces[vIndex],
    bar: vBar,
    leftInBar: vLeft,
    offcutMm: vBar == null ? 0 : vBars.bars[vBar - 1].offcutMm(vBars.kerfMm),
  );
}

/// Barres de plinthes du chantier, pièce par pièce ou en partageant les chutes entre pièces. Les
/// pièces qui ont la même barre (longueur, trait de scie, épaisseur) sont coupées ensemble ; les
/// autres gardent leurs barres.
({int separate, int shared}) worksiteBaseboardBars(Worksite pWorksite) {
  var vSeparate = 0;
  final vGroups = <(int, int, int), List<BaseboardPiece>>{};
  final vSettings = <(int, int, int), BaseboardSettings>{};
  for (final vRoom in pWorksite.rooms) {
    final vPieces = baseboardPieces(vRoom, vRoom.baseboard);
    if (vPieces.isEmpty) {
      continue;
    }
    vSeparate += planBaseboardBars(vPieces, vRoom.baseboard).bars.length;
    final vKey = (vRoom.baseboard.barLengthMm, vRoom.baseboard.kerfMm, vRoom.baseboard.thicknessMm);
    vGroups.putIfAbsent(vKey, () => []).addAll(vPieces);
    vSettings[vKey] = vRoom.baseboard;
  }
  var vShared = 0;
  for (final vEntry in vGroups.entries) {
    vShared += planBaseboardBars(vEntry.value, vSettings[vEntry.key]!).bars.length;
  }

  return (separate: vSeparate, shared: vShared);
}
