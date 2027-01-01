import 'dart:typed_data';

import 'tessera.dart';

/// Com'è andata la scrittura di un testo. L'ordine è quello del firmware.
enum EsitoTesto {
  scritto('Testo scritto'),
  nessunPc('Nessun PC sulla porta USB della scheda'),
  interrotto('Scrittura interrotta'),
  rifiutato('Testo rifiutato dalla scheda');

  const EsitoTesto(this.descrizione);

  final String descrizione;
}

/// Com'è andata la lettura di una tessera. L'ordine è quello del firmware.
enum EsitoLettura {
  trovata('Tessera letta'),
  nessuna('Nessuna tessera vicino al lettore'),
  senzaLettore('Lettore RC522 non trovato: controlla i fili');

  const EsitoLettura(this.descrizione);

  final String descrizione;
}

/// Il linguaggio tra app ed ESP32. Ogni messaggio è un codice con i suoi dati.
/// Deve restare uguale a firmware/src/protocollo.h: lo controlla un test.
abstract final class Protocollo {
  static const servizio = 'e957ef81-1fc9-4bd6-b934-f7b02668b0dc';
  static const comando = '65684478-f0fc-47e8-a37d-3ae24c1f0d0b';
  static const stato = '47f0a916-e4e5-4086-9920-5f4882b72158';

  static const codiceLed = 0x01;
  static const codiceTesto = 0x02;
  static const codiceTessera = 0x03;
  static const codiceDump = 0x04;
  static const codiceRadio = 0x05;
  static const testoMassimo = 200;

  static Uint8List comandoLed(bool acceso) =>
      Uint8List.fromList([codiceLed, acceso ? 1 : 0]);

  /// Lo stato del LED, o null se il messaggio non è quello previsto.
  static bool? leggiLed(List<int> dati) {
    if (dati.length != 2 || dati[0] != codiceLed || dati[1] > 1) return null;
    return dati[1] == 1;
  }

  /// Perché la scheda non può scrivere [testo], o null se può.
  static String? erroreTesto(String testo) {
    if (testo.trim().isEmpty) return 'Il testo è vuoto';
    if (testo.length > testoMassimo) {
      return 'Troppo lungo: ${testo.length} caratteri su $testoMassimo';
    }
    for (final c in testo.runes) {
      if (c != 0x0a && c != 0x09 && (c < 0x20 || c > 0x7e)) {
        return 'Carattere non supportato: ${String.fromCharCode(c)}';
      }
    }
    return null;
  }

  /// Da usare solo se [erroreTesto] è null.
  static Uint8List comandoTesto(String testo) =>
      Uint8List.fromList([codiceTesto, ...testo.codeUnits]);

  static Uint8List comandoTessera() => Uint8List.fromList([codiceTessera]);

  static Uint8List comandoDump() => Uint8List.fromList([codiceDump]);

  static Uint8List comandoCercaRadio() => Uint8List.fromList([codiceRadio]);

  /// Risposta alla ricerca del modulo radio: true se presente, null se il
  /// messaggio non è quello previsto.
  static bool? leggiRadio(List<int> dati) {
    if (dati.length < 2 || dati[0] != codiceRadio) return null;
    return dati[1] == 1;
  }

  /// L'esito di una lettura, con la tessera solo se è stata trovata.
  static (EsitoLettura, Tessera?)? leggiTessera(List<int> dati) {
    if (dati.length < 2 || dati[0] != codiceTessera) return null;
    if (dati[1] >= EsitoLettura.values.length) return null;
    final esito = EsitoLettura.values[dati[1]];
    if (esito != EsitoLettura.trovata) return (esito, null);
    if (dati.length < 6) return null;
    final tessera = Tessera(
      atqa: dati[2] << 8 | dati[3],
      sak: dati[4],
      uid: dati.sublist(5),
    );
    return (esito, tessera);
  }

  static EsitoTesto? leggiEsito(List<int> dati) {
    if (dati.length != 2 || dati[0] != codiceTesto) return null;
    return dati[1] < EsitoTesto.values.length
        ? EsitoTesto.values[dati[1]]
        : null;
  }
}
