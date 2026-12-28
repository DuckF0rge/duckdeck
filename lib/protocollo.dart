import 'dart:typed_data';

/// Il linguaggio tra app ed ESP32. Ogni messaggio è [codice, valore].
/// Deve restare uguale a firmware/src/protocollo.h: lo controlla un test.
abstract final class Protocollo {
  static const servizio = 'e957ef81-1fc9-4bd6-b934-f7b02668b0dc';
  static const comando = '65684478-f0fc-47e8-a37d-3ae24c1f0d0b';
  static const stato = '47f0a916-e4e5-4086-9920-5f4882b72158';

  static const codiceLed = 0x01;

  static Uint8List comandoLed(bool acceso) =>
      Uint8List.fromList([codiceLed, acceso ? 1 : 0]);

  /// Lo stato del LED, o null se il messaggio non è quello previsto.
  static bool? leggiLed(List<int> dati) {
    if (dati.length != 2 || dati[0] != codiceLed || dati[1] > 1) return null;
    return dati[1] == 1;
  }
}
