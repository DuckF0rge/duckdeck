import 'package:duckdeck/segnale.dart';
import 'package:flutter_test/flutter_test.dart';

Segnale segnale(Iterable<int> letture) {
  final s = Segnale();
  letture.forEach(s.aggiungi);
  return s;
}

void main() {
  test('senza letture non inventa valori', () {
    expect(Segnale().dbm, isNull);
    expect(Segnale().forza, 0);
    expect(Segnale().andamento, Andamento.stabile);
  });

  test('un singolo picco viene smorzato', () {
    expect(segnale([-80, -80, -80, -50]).dbm, -68);
  });

  test('le piccole oscillazioni non sono un movimento', () {
    final s = segnale([-70, -73, -69, -72, -70, -68, -71]);

    expect(s.andamento, Andamento.stabile);
  });

  test('un segnale che cresce indica avvicinamento', () {
    final s = segnale([-90, -85, -80, -75, -70]);

    expect(s.andamento, Andamento.avvicinamento);
  });

  test('un segnale che cala indica allontanamento', () {
    final s = segnale([-50, -55, -60, -65, -70]);

    expect(s.andamento, Andamento.allontanamento);
  });

  test('la forza resta tra 0 e 1', () {
    expect(segnale([-120]).forza, 0);
    expect(segnale([-70]).forza, closeTo(0.5, 0.001));
    expect(segnale([-20]).forza, 1);
  });
}
