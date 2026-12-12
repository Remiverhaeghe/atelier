import 'package:atelier/logic/climate_history.dart';
import 'package:atelier/logic/laying_readiness.dart';
import 'package:flutter_test/flutter_test.dart';

ClimateLog log(List<double> pHumidity) => ClimateLog(
  days: [
    for (var vIndex = 0; vIndex < pHumidity.length; vIndex++)
      ClimateDay(
        day: DateTime(2026, 11, 1 + vIndex),
        tempC: 19,
        humidity: pHumidity[vIndex],
        maxHumidity: pHumidity[vIndex] + 4,
        count: 24,
      ),
  ],
);

void main() {
  test('trop peu de jours relevés : pas d\'avis', () {
    final vResult = layingReadiness(log([50, 51, 50, 52]), LayingWork.floor);

    expect(vResult.verdict, LayingVerdict.notEnough);
    expect(vResult.days, 4);
    expect(layingReadiness(const ClimateLog(), LayingWork.paint).verdict, LayingVerdict.notEnough);
  });

  test('sec et stable : feu vert pour le parquet comme pour la peinture', () {
    final vLog = log([52, 54, 53, 55, 54, 53, 52]);
    final vFloor = layingReadiness(vLog, LayingWork.floor);

    expect(vFloor.verdict, LayingVerdict.ready);
    expect(vFloor.days, 7);
    expect(vFloor.mean, closeTo(53.28, 0.01));
    expect(vFloor.spread, 3);
    expect(layingReadiness(vLog, LayingWork.paint).verdict, LayingVerdict.ready);
  });

  test('moyenne entre 60 et 65 % : la peinture passe, le parquet attend', () {
    final vLog = log([62, 63, 62, 64, 63, 62, 63]);

    expect(layingReadiness(vLog, LayingWork.paint).verdict, LayingVerdict.ready);
    expect(layingReadiness(vLog, LayingWork.floor).verdict, LayingVerdict.wait);
  });

  test('humidité qui varie de plus de 5 points : on attend', () {
    final vResult = layingReadiness(log([48, 55, 50, 49, 56, 50, 49]), LayingWork.paint);

    expect(vResult.verdict, LayingVerdict.wait);
    expect(vResult.spread, 8);
  });

  test('un jour entre 65 et 70 % : on attend ; au-dessus de 70 % : humide', () {
    expect(
      layingReadiness(log([60, 60, 67, 60, 60]), LayingWork.paint).verdict,
      LayingVerdict.wait,
    );
    expect(
      layingReadiness(log([60, 60, 72, 60, 60]), LayingWork.paint).verdict,
      LayingVerdict.damp,
    );
  });

  test('seule la dernière semaine compte', () {
    final vLog = log([85, 85, 85, 85, 52, 53, 52, 53, 52, 53, 52]);

    expect(layingReadiness(vLog, LayingWork.floor).verdict, LayingVerdict.ready);
  });
}
