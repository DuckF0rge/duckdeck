/// Un possibile localizzatore, riconosciuto da come si annuncia.
class Tracker {
  const Tracker(this.tipo, {this.separato});

  final String tipo;

  /// true se dichiara di essere lontano dal proprietario, null se non lo dice.
  final bool? separato;

  String get stato => switch (separato) {
    true => 'lontano dal proprietario',
    false => 'vicino al proprietario',
    null => 'stato sconosciuto',
  };
}

/// Forma completa di un UUID Bluetooth breve, come la fornisce la libreria.
String uuidCompleto(String breve) => '0000$breve-0000-1000-8000-00805f9b34fb';

const _apple = 0x004c;

final _dult = uuidCompleto('fcb2');
final _google = uuidCompleto('feaa');

/// Marche riconoscibili dal solo servizio che annunciano.
final _marche = {
  uuidCompleto('fd5a'): 'Samsung SmartTag',
  uuidCompleto('feed'): 'Tile',
  uuidCompleto('fe33'): 'Chipolo',
  uuidCompleto('fa25'): 'Pebblebee',
};

/// Restituisce il tracker descritto dall'annuncio, o null se non lo sembra.
///
/// Le firme vengono dal codice di AirGuard (TU Darmstadt) e dalla bozza IETF
/// "Detecting Unwanted Location Trackers", che usa il servizio FCB2.
Tracker? riconosciTracker({
  Map<int, List<int>> produttore = const {},
  Map<String, List<int>> datiServizio = const {},
  Iterable<String> servizi = const [],
}) {
  // Standard comune: il bit più basso del secondo byte vale 1 se il
  // proprietario è vicino.
  final dult = datiServizio[_dult];
  if (dult != null && dult.length >= 2) {
    return Tracker('Localizzatore', separato: dult[1] & 1 == 0);
  }

  // Rete Dov'è: 0x12, lunghezza (0x19 se lontano dal proprietario), stato.
  // Anche iPhone e AirPods usano questo formato: li distinguono due bit.
  final apple = produttore[_apple];
  if (apple != null && apple.length >= 3 && apple[0] == 0x12) {
    final separato = apple[1] == 0x19;
    final genere = (apple[2] >> 4) & 3;
    if (genere == 1) return Tracker('AirTag', separato: separato);
    if (genere == 2) return Tracker('Accessorio Dov\'è', separato: separato);
  }

  // Rete Google: 0x40 o 0x41. Lo stesso servizio è usato dai beacon
  // Eddystone, che però iniziano con altri valori.
  final google = datiServizio[_google];
  if (google != null && google.isNotEmpty && google[0] & 0xfe == 0x40) {
    return Tracker('Tracker rete Google', separato: google[0] & 1 == 1);
  }

  for (final servizio in [...servizi, ...datiServizio.keys]) {
    final marca = _marche[servizio];
    if (marca != null) return Tracker(marca);
  }
  return null;
}
