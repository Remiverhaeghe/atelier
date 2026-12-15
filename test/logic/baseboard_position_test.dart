import 'package:atelier/logic/baseboard.dart';
import 'package:atelier/logic/room.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/rooms.dart';

void main() {
  group('position de chaque morceau sur son mur', () {
    test('morceaux égaux : chacun commence où finit le précédent', () {
      final vPieces = baseboardPieces(
        const Room(id: 'r', name: 'R', walls: [Wall(lengthMm: 4801)], closed: false),
        const BaseboardSettings(),
      );

      expect(vPieces.map((pPiece) => pPiece.startMm), [0, 1601, 3201]);
    });

    test('après une porte, le morceau commence au chambranle', () {
      final vRoom = rectangleRoom();
      final vWithDoor = vRoom.copyWith(
        walls: [...vRoom.walls]
          ..[0] = const Wall(
            lengthMm: 4000,
            openings: [Opening(kind: OpeningKind.door, offsetMm: 300, widthMm: 830)],
          ),
      );

      final vPieces = baseboardPieces(vWithDoor, const BaseboardSettings());

      expect(vPieces.take(3).map((pPiece) => pPiece.startMm), [0, 1130, 2565]);
      expect(vPieces[3].wallNumber, 2);
      expect(vPieces[3].startMm, 0);
    });

    test('moins de barres : barres entières puis le reste, à la suite', () {
      final vPieces = baseboardPieces(
        rectangleRoom(),
        const BaseboardSettings(fewestBars: true),
      );

      expect(vPieces[0].startMm, 0);
      expect(vPieces[1].startMm, vPieces[0].lengthMm);
    });
  });

  group('jonctions droites', () {
    const vStraight = BaseboardSettings(straightJoints: true);

    test('deux morceaux d\'un même mur se joignent par une coupe droite', () {
      final vPieces = baseboardPieces(rectangleRoom(), vStraight);

      expect(vPieces.first.startCut.kind, EndCutKind.insideMiter);
      expect(vPieces.first.endCut.kind, EndCutKind.square);
      expect(vPieces[1].startCut.kind, EndCutKind.square);
      expect(vPieces[1].endCut.kind, EndCutKind.insideMiter);
      expect(
        vPieces.every((pPiece) => pPiece.startCut.kind != EndCutKind.scarf),
        isTrue,
      );
    });

    test('avec moins de barres, la barre entière n\'a plus de débord de biseau', () {
      final vPieces = baseboardPieces(
        rectangleRoom(),
        const BaseboardSettings(fewestBars: true, straightJoints: true),
      );

      expect(vPieces.first.endCut.kind, EndCutKind.square);
      expect(vPieces.first.lengthMm, 2400);
      expect(vPieces.every((pPiece) => pPiece.stockMm(15) <= 2400), isTrue);
    });

    test('seuls les morceaux d\'un coin demandent un angle', () {
      final vRoom = rectangleRoom();
      final vWithDoor = vRoom.copyWith(
        walls: [...vRoom.walls]
          ..[0] = const Wall(
            lengthMm: 4000,
            openings: [Opening(kind: OpeningKind.door, offsetMm: 1000, widthMm: 830)],
          ),
      );

      final vPieces = baseboardPieces(vWithDoor, vStraight);

      expect(vPieces[0].hasAngle, isTrue);
      expect(vPieces[1].hasAngle, isTrue);
      expect(
        const BaseboardPiece(
          wallNumber: 1,
          lengthMm: 500,
          startCut: EndCut.square,
          endCut: EndCut.square,
        ).hasAngle,
        isFalse,
      );
    });

    test('le réglage se relit, et un ancien réglage garde les biseaux', () {
      expect(BaseboardSettings.fromJson(vStraight.toJson()).straightJoints, isTrue);
      expect(BaseboardSettings.fromJson(const {'barLengthMm': 2400}).straightJoints, isFalse);
      expect(const BaseboardSettings().copyWith(straightJoints: true).straightJoints, isTrue);
      expect(const BaseboardSettings().jointCut.kind, EndCutKind.scarf);
      expect(vStraight.jointCut.kind, EndCutKind.square);
    });
  });
}
