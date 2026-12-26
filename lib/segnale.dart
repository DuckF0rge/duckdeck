enum Andamento { avvicinamento, allontanamento, stabile }

/// Rende leggibile il segnale di un dispositivo, che anche da fermo oscilla
/// di parecchi dBm tra un annuncio e l'altro.
///
/// Tiene due medie: una rapida e una lenta. Se la rapida supera la lenta il
/// segnale sta crescendo, quindi ci si sta avvicinando.
class Segnale {
  static const _pesoRapida = 0.4;
  static const _pesoLenta = 0.1;

  /// Differenza in dBm sotto la quale consideriamo il segnale fermo.
  static const _soglia = 3.0;

  double? _rapida;
  double? _lenta;

  /// Il segnale medio in dBm, o null se non è arrivato ancora nulla.
  int? get dbm => _rapida?.round();

  void aggiungi(int dbm) {
    _rapida = _media(_rapida, dbm, _pesoRapida);
    _lenta = _media(_lenta, dbm, _pesoLenta);
  }

  static double _media(double? prima, int nuovo, double peso) =>
      prima == null ? nuovo.toDouble() : prima + (nuovo - prima) * peso;

  /// Da 0 (-100 dBm o meno) a 1 (-40 dBm o più), per l'indicatore.
  double get forza {
    final rapida = _rapida;
    if (rapida == null) return 0;
    return ((rapida + 100) / 60).clamp(0.0, 1.0).toDouble();
  }

  Andamento get andamento {
    final rapida = _rapida;
    final lenta = _lenta;
    if (rapida == null || lenta == null) return Andamento.stabile;
    if (rapida - lenta > _soglia) return Andamento.avvicinamento;
    if (lenta - rapida > _soglia) return Andamento.allontanamento;
    return Andamento.stabile;
  }
}
