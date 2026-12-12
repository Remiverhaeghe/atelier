/// Feu vert avant de poser un parquet ou de peindre, d'après le suivi d'humidité de la pièce.
///
/// Le suivi donne une moyenne par jour : la pièce est prête quand elle est restée sèche et
/// stable sur la dernière semaine relevée. Un indicateur, pas une mesure de chape ou de
/// support : le taux d'humidité du support se vérifie à part (voir `floor_prep.dart`).
library;

import 'climate_history.dart';
import 'indoor_climate.dart';

/// Travail à lancer : le parquet est plus sensible à l'air humide que la peinture.
enum LayingWork { floor, paint }

/// Réponse du feu vert.
enum LayingVerdict {
  /// Pas assez de jours relevés pour juger.
  notEnough,

  /// Sec et stable : on peut y aller.
  ready,

  /// Pas encore : trop humide ou trop variable, attendre et aérer.
  wait,

  /// Air humide de façon nette : régler l'humidité avant tout.
  damp,
}

/// Jours regardés, finissant au dernier relevé.
const layingWindowDays = 7;

/// Jours relevés au moins pour donner un avis.
const layingMinDays = 5;

/// Humidité moyenne au-dessus de laquelle un parquet attend.
const layingFloorMeanMax = 60.0;

/// Écart maximal entre le jour le plus sec et le plus humide de la semaine, en points.
const layingSpreadMax = 5.0;

/// Résultat : le verdict et les chiffres sur lesquels il s'appuie.
typedef LayingReadiness = ({LayingVerdict verdict, int days, double mean, double spread});

/// Feu vert de la pièce pour [pWork], d'après son suivi [pLog].
LayingReadiness layingReadiness(ClimateLog pLog, LayingWork pWork) {
  final vDays = recentClimateDays(pLog.days, layingWindowDays);
  if (vDays.length < layingMinDays) {
    return (verdict: LayingVerdict.notEnough, days: vDays.length, mean: 0, spread: 0);
  }
  final vValues = [for (final vDay in vDays) vDay.humidity];
  final vMean = vValues.reduce((pA, pB) => pA + pB) / vValues.length;
  final vHigh = vValues.reduce((pA, pB) => pA > pB ? pA : pB);
  final vLow = vValues.reduce((pA, pB) => pA < pB ? pA : pB);
  final vSpread = vHigh - vLow;
  final LayingVerdict rVerdict;
  if (vHigh > dampHumidity) {
    rVerdict = LayingVerdict.damp;
  } else if (vHigh > settledHumidity ||
      vSpread > layingSpreadMax ||
      (pWork == LayingWork.floor && vMean > layingFloorMeanMax)) {
    rVerdict = LayingVerdict.wait;
  } else {
    rVerdict = LayingVerdict.ready;
  }

  return (verdict: rVerdict, days: vDays.length, mean: vMean, spread: vSpread);
}
