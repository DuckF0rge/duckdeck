import 'package:duckdeck/tessera.dart';
import 'package:flutter_test/flutter_test.dart';

Tessera tessera(int sak, {int atqa = 0x0004, List<int> uid = const [1]}) =>
    Tessera(atqa: atqa, sak: sak, uid: uid);

void main() {
  test('le MIFARE Classic sono deboli', () {
    for (final sak in [0x08, 0x18, 0x09, 0x88]) {
      expect(tessera(sak).tipo, 'MIFARE Classic');
      expect(tessera(sak).robustezza, Robustezza.debole);
    }
  });

  test('Ultralight e NTAG sono deboli', () {
    expect(tessera(0x00).tipo, contains('NTAG'));
    expect(tessera(0x00).robustezza, Robustezza.debole);
  });

  test('distingue le DESFire dalle altre tessere con chip', () {
    expect(tessera(0x20, atqa: 0x0344).tipo, contains('DESFire'));
    expect(tessera(0x20).tipo, 'Tessera con chip');
    expect(tessera(0x20).robustezza, Robustezza.buona);
  });

  test('non giudica quello che non riconosce', () {
    expect(tessera(0x01).robustezza, Robustezza.ignota);
  });

  test('scrive il numero e riconosce quelli casuali', () {
    expect(tessera(0, uid: [0x04, 0xa1, 0x0f]).uidLeggibile, '04:a1:0f');
    expect(tessera(0x20, uid: [0x08, 1, 2, 3]).uidCasuale, isTrue);
    expect(tessera(0x20, uid: [0x04, 1, 2, 3]).uidCasuale, isFalse);
    expect(
      tessera(0x20, uid: [0x08, 1, 2, 3, 4, 5, 6]).uidCasuale,
      isFalse,
    );
  });
}
