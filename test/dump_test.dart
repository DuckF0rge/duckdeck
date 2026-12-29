import 'package:duckdeck/dump.dart';
import 'package:duckdeck/tessera.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('interpreta l\'intestazione di un settore', () {
    final m = leggiMessaggioDump([0x00, 3, 0, 1, 5]);
    expect(m, isA<HeaderSettore>());
    final h = m! as HeaderSettore;
    expect(h.settore, 3);
    expect(h.esito, EsitoSettore.letto);
    expect(h.keyType, 1);
    expect(h.keyIndex, 5);
  });

  test('interpreta un blocco da 16 byte', () {
    final dati = List.generate(16, (i) => i);
    final m = leggiMessaggioDump([0x01, 2, 1, ...dati]);
    expect(m, isA<BloccoDump>());
    final b = m! as BloccoDump;
    expect(b.settore, 2);
    expect(b.blocco, 1);
    expect(b.dati, dati);
  });

  test('interpreta fine ed errore', () {
    expect((leggiMessaggioDump([0x02, 16, 14])! as DumpFinito).letti, 14);
    expect((leggiMessaggioDump([0x03, 1]) as DumpErrore).motivo,
        contains('Classic'));
  });

  test('scarta i messaggi malformati', () {
    expect(leggiMessaggioDump([]), isNull);
    expect(leggiMessaggioDump([0x00, 1]), isNull); // intestazione corta
    expect(leggiMessaggioDump([0x00, 1, 9, 0, 0]), isNull); // esito ignoto
    expect(leggiMessaggioDump([0x01, 1, 0, 1, 2]), isNull); // blocco corto
    expect(leggiMessaggioDump([0x09]), isNull); // tipo ignoto
  });

  test('mette insieme i messaggi in un dump e lo salva e rilegge', () {
    final costruttore = CostruttoreDump()
      ..aggiungi(const HeaderSettore(0, EsitoSettore.letto, 0, 0))
      ..aggiungi(BloccoDump(0, 0, List.filled(16, 0xab)))
      ..aggiungi(const HeaderSettore(1, EsitoSettore.nessunaChiave, 0xff, 0xff));

    final dump = costruttore.costruisci(
      const Tessera(atqa: 0x0004, sak: 0x08, uid: [0x04, 0xa1, 0xb2, 0xc3]),
      const DumpFinito(2, 1),
    );

    expect(dump.settori, hasLength(2));
    expect(dump.completo, isTrue);
    expect(dump.settori.first.blocchi[0], List.filled(16, 0xab));
    expect(dump.settori[1].esito, EsitoSettore.nessunaChiave);
    expect(dump.tessera.tipo, 'MIFARE Classic');

    final riletto = dumpDaJson(dumpInJson([dump])).single;
    expect(riletto.tessera.uidLeggibile, '04:a1:b2:c3');
    expect(riletto.letti, 1);
    expect(riletto.settori.first.blocchi[0], List.filled(16, 0xab));
    expect(riletto.settori[1].blocchi, isEmpty);
  });
}
