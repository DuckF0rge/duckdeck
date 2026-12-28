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
  });

  test('il comando del LED è codice e valore', () {
    expect(Protocollo.comandoLed(true), [0x01, 1]);
    expect(Protocollo.comandoLed(false), [0x01, 0]);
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
