import 'package:duckdeck/frasi.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('le frasi sopravvivono a salvataggio e rilettura', () {
    const frasi = [
      Frase(nome: 'Stato', testo: 'git status', invio: true),
      Frase(nome: 'Firma', testo: 'riga 1\nriga "2"'),
    ];

    final rilette = frasiDaJson(frasiInJson(frasi));

    expect(rilette.map((f) => f.nome), ['Stato', 'Firma']);
    expect(rilette.last.testo, 'riga 1\nriga "2"');
    expect(rilette.map((f) => f.invio), [true, false]);
  });

  test('Invio si aggiunge solo se richiesto', () {
    expect(const Frase(nome: 'a', testo: 'ls').daScrivere, 'ls');
    expect(
      const Frase(nome: 'a', testo: 'ls', invio: true).daScrivere,
      'ls\n',
    );
  });
}
