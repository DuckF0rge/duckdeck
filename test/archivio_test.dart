import 'package:duckdeck/archivio.dart';
import 'package:duckdeck/scanner.dart';
import 'package:flutter_test/flutter_test.dart';

Dispositivo dispositivo(String ip, [String? nome]) =>
    Dispositivo(ip: ip, nome: nome, porteAperte: const []);

void main() {
  test('un dispositivo mai salvato non è conosciuto', () {
    expect(Archivio().etichetta(dispositivo('192.168.1.10')), isNull);
  });

  test('chi ha un nome resta conosciuto anche se cambia IP', () {
    final archivio = Archivio()
      ..ricorda(dispositivo('192.168.1.10', 'tv.lan'), 'TV salotto');

    expect(
      archivio.etichetta(dispositivo('192.168.1.77', 'tv.lan')),
      'TV salotto',
    );
  });

  test('un altro dispositivo sullo stesso IP non eredita l\'etichetta', () {
    final archivio = Archivio()
      ..ricorda(dispositivo('192.168.1.10', 'tv.lan'), 'TV salotto');

    expect(archivio.etichetta(dispositivo('192.168.1.10')), isNull);
    expect(archivio.etichetta(dispositivo('192.168.1.10', 'pc.lan')), isNull);
  });

  test('senza nome si riconosce dall\'IP', () {
    final archivio = Archivio()
      ..ricorda(dispositivo('192.168.1.20'), 'Stampante');

    expect(archivio.etichetta(dispositivo('192.168.1.20')), 'Stampante');
  });

  test('i nuovi escludono i conosciuti e il telefono stesso', () {
    final telefono = dispositivo('192.168.1.5');
    final tv = dispositivo('192.168.1.10', 'tv.lan');
    final intruso = dispositivo('192.168.1.99');
    final archivio = Archivio()..ricorda(tv, 'TV salotto');

    expect(
      archivio.nuovi([telefono, tv, intruso], mioIp: '192.168.1.5'),
      [intruso],
    );
  });

  test('un dispositivo dimenticato torna nuovo', () {
    final tv = dispositivo('192.168.1.10', 'tv.lan');
    final archivio = Archivio()
      ..ricorda(tv, 'TV salotto')
      ..dimentica(tv);

    expect(archivio.nuovi([tv]), [tv]);
  });

  test('dimenticare toglie il dispositivo', () {
    final d = dispositivo('192.168.1.20');
    final archivio = Archivio()
      ..ricorda(d, 'Stampante')
      ..dimentica(d);

    expect(archivio.etichetta(d), isNull);
  });

  test('i dati sopravvivono a salvataggio e rilettura', () {
    final d = dispositivo('192.168.1.20');
    final archivio = Archivio()..ricorda(d, 'Stampante di papà');

    expect(
      Archivio.daJson(archivio.inJson()).etichetta(d),
      'Stampante di papà',
    );
  });
}
