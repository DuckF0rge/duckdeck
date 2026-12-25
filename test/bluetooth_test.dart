import 'package:duckdeck/bluetooth.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('più annunci dello stesso dispositivo danno una voce sola', () {
    final elenco = ElencoBle()
      ..aggiorna(id: 'aa', nome: 'Cuffie', segnale: -70)
      ..aggiorna(id: 'aa', nome: 'Cuffie', segnale: -50);

    expect(elenco.quanti, 1);
    expect(elenco.ordinati.single.segnale, -50);
  });

  test('un annuncio senza nome non cancella il nome già visto', () {
    final elenco = ElencoBle()
      ..aggiorna(id: 'aa', nome: 'Cuffie', segnale: -70)
      ..aggiorna(id: 'aa', segnale: -72)
      ..aggiorna(id: 'aa', nome: '', segnale: -73);

    expect(elenco.ordinati.single.nome, 'Cuffie');
  });

  test('il segnale più forte sta in cima, chi non ne ha in fondo', () {
    final elenco = ElencoBle()
      ..aggiorna(id: 'ignoto')
      ..aggiorna(id: 'lontano', segnale: -90)
      ..aggiorna(id: 'vicino', segnale: -40);

    expect(elenco.ordinati.map((d) => d.id), ['vicino', 'lontano', 'ignoto']);
  });

  test('la vicinanza segue la potenza del segnale', () {
    String vicinanza(int? s) => DispositivoBle(id: 'x', segnale: s).vicinanza;

    expect(vicinanza(-60), 'molto vicino');
    expect(vicinanza(-80), 'vicino');
    expect(vicinanza(-81), 'lontano');
    expect(vicinanza(null), 'segnale sconosciuto');
  });
}
