import 'package:duckdeck/bluetooth.dart';
import 'package:duckdeck/tracker.dart';
import 'package:flutter_test/flutter_test.dart';

Tracker? apple(List<int> dati) => riconosciTracker(produttore: {0x004c: dati});

Tracker? servizio(String uuid, List<int> dati) =>
    riconosciTracker(datiServizio: {uuidCompleto(uuid): dati});

void main() {
  test('riconosce un AirTag e se è lontano dal proprietario', () {
    expect(apple([0x12, 0x19, 0x10, 0])?.tipo, 'AirTag');
    expect(apple([0x12, 0x19, 0x10, 0])?.separato, isTrue);
    expect(apple([0x12, 0x02, 0x10, 0])?.separato, isFalse);
  });

  test('il livello di batteria non confonde il riconoscimento', () {
    expect(apple([0x12, 0x19, 0xd0, 0])?.tipo, 'AirTag');
  });

  test('iPhone, AirPods e altri annunci Apple non sono tracker', () {
    expect(apple([0x12, 0x02, 0x00, 0]), isNull);
    expect(apple([0x12, 0x19, 0x30, 0]), isNull);
    expect(apple([0x10, 0x05, 0x10, 0]), isNull);
    expect(apple([0x12]), isNull);
  });

  test('distingue i tracker Google dai beacon Eddystone', () {
    expect(servizio('feaa', [0x40])?.separato, isFalse);
    expect(servizio('feaa', [0x41])?.separato, isTrue);
    expect(servizio('feaa', [0x10]), isNull);
    expect(servizio('feaa', []), isNull);
  });

  test('riconosce lo standard comune e il bit del proprietario', () {
    expect(servizio('fcb2', [0x01, 0x00])?.separato, isTrue);
    expect(servizio('fcb2', [0x01, 0x01])?.separato, isFalse);
  });

  test('riconosce le marche dal servizio annunciato', () {
    final tile = riconosciTracker(servizi: [uuidCompleto('feed')]);

    expect(tile?.tipo, 'Tile');
    expect(tile?.separato, isNull);
    expect(servizio('fd5a', [0])?.tipo, 'Samsung SmartTag');
    expect(riconosciTracker(servizi: [uuidCompleto('180f')]), isNull);
  });

  test('i tracker stanno in cima e restano riconosciuti', () {
    final elenco = ElencoBle()
      ..aggiorna(id: 'cuffie', segnale: -40)
      ..aggiorna(id: 'tag', segnale: -90, tracker: const Tracker('AirTag'))
      ..aggiorna(id: 'tag', segnale: -88);

    expect(elenco.ordinati.map((d) => d.id), ['tag', 'cuffie']);
    expect(elenco.tracker, 1);
    expect(elenco.ordinati.first.titolo, 'AirTag');
  });
}
