import 'package:atelier/logic/baseboard.dart';
import 'package:atelier/logic/baseboard_bars.dart';
import 'package:atelier/logic/room.dart';
import 'package:atelier/logic/shopping.dart';
import 'package:atelier/logic/worksite.dart';
import 'package:flutter_test/flutter_test.dart';

/// Pièce d'un seul mur ouvert de [pLength] mm : un morceau à coupes droites.
Room _wall(String pId, int pLength, {BaseboardSettings pSettings = const BaseboardSettings()}) =>
    Room(
      id: pId,
      name: pId,
      walls: [Wall(lengthMm: pLength)],
      closed: false,
      baseboard: pSettings,
    );

void main() {
  test('deux petites pièces tiennent dans une seule barre en partageant la chute', () {
    final vWorksite = Worksite(id: 'w', name: 'W', rooms: [_wall('a', 1100), _wall('b', 1100)]);

    final vBars = worksiteBaseboardBars(vWorksite);

    expect(vBars.separate, 2);
    expect(vBars.shared, 1);
  });

  test('la liste de courses ne compte les barres partagées que si le réglage est actif', () {
    final vWorksite = Worksite(id: 'w', name: 'W', rooms: [_wall('a', 1100), _wall('b', 1100)]);
    int bars(Worksite pWorksite) => shoppingList(
      pWorksite,
    ).firstWhere((pLine) => pLine.item == ShoppingItem.baseboardBars).quantity;

    expect(bars(vWorksite), 2);
    expect(bars(vWorksite.copyWith(shareBaseboardOffcuts: true)), 1);
  });

  test('des barres différentes ne se mélangent pas', () {
    final vWorksite = Worksite(
      id: 'w',
      name: 'W',
      rooms: [
        _wall('a', 1100),
        _wall('b', 1100, pSettings: const BaseboardSettings(barLengthMm: 2000)),
        _wall('vide', 0),
      ],
    );

    final vBars = worksiteBaseboardBars(vWorksite);

    expect(vBars.separate, 2);
    expect(vBars.shared, 2);
  });

  test('le réglage se relit, absent il reste coupé', () {
    const vOn = Worksite(id: 'w', name: 'W', shareBaseboardOffcuts: true);

    expect(Worksite.fromJson(vOn.toJson()).shareBaseboardOffcuts, isTrue);
    expect(
      Worksite.fromJson(const Worksite(id: 'w', name: 'W').toJson()).shareBaseboardOffcuts,
      isFalse,
    );
    expect(
      const Worksite(id: 'w', name: 'W').toJson().containsKey('shareBaseboardOffcuts'),
      isFalse,
    );
  });
}
