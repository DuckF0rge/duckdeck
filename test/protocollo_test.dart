import 'dart:io';

import 'package:duckdeck/protocollo.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('app e firmware usano gli stessi identificativi', () {
    final firmware = File('firmware/src/protocollo.h').readAsStringSync();

    expect(firmware, contains('kServizio[] = "${Protocollo.servizio}"'));
    expect(firmware, contains('kComando[] = "${Protocollo.comando}"'));
    expect(firmware, contains('kStato[] = "${Protocollo.stato}"'));
    expect(firmware, contains('kLed = 0x01'));
    expect(Protocollo.codiceLed, 0x01);
    expect(firmware, contains('kTesto = 0x02'));
    expect(Protocollo.codiceTesto, 0x02);
    expect(
      firmware,
      contains('kTestoMax = ${Protocollo.testoMassimo};'),
    );
    for (final e in EsitoTesto.values) {
      expect(firmware, contains('${e.name} = ${e.index}'));
    }
  });

  test('il comando del LED è codice e valore', () {
    expect(Protocollo.comandoLed(true), [0x01, 1]);
    expect(Protocollo.comandoLed(false), [0x01, 0]);
  });

  test('il comando di testo è codice e caratteri', () {
    expect(Protocollo.comandoTesto('Hi\n'), [0x02, 0x48, 0x69, 0x0a]);
  });

  test('accetta solo ciò che la scheda sa scrivere', () {
    expect(Protocollo.erroreTesto('git status\t-s ~/@{}\n'), isNull);
    expect(Protocollo.erroreTesto('a' * 200), isNull);
    expect(Protocollo.erroreTesto('a' * 201), isNotNull);
    expect(Protocollo.erroreTesto('perché'), contains('é'));
    expect(Protocollo.erroreTesto('ciao 🦆'), contains('🦆'));
    expect(Protocollo.erroreTesto(' \n'), isNotNull);
  });

  test('legge l\'esito e scarta quelli sconosciuti', () {
    expect(Protocollo.leggiEsito([0x02, 0]), EsitoTesto.scritto);
    expect(Protocollo.leggiEsito([0x02, 3]), EsitoTesto.rifiutato);
    expect(Protocollo.leggiEsito([0x02, 4]), isNull);
    expect(Protocollo.leggiEsito([0x01, 0]), isNull);
  });

  test('legge lo stato e scarta i messaggi non previsti', () {
    expect(Protocollo.leggiLed([0x01, 1]), isTrue);
    expect(Protocollo.leggiLed([0x01, 0]), isFalse);
    expect(Protocollo.leggiLed([0x01, 2]), isNull);
    expect(Protocollo.leggiLed([0x09, 1]), isNull);
    expect(Protocollo.leggiLed([0x01]), isNull);
    expect(Protocollo.leggiLed([]), isNull);
  });
}
