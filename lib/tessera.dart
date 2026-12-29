/// Quanto è facile copiare una tessera, a giudicare dal suo tipo.
enum Robustezza {
  debole('Facile da copiare'),
  buona('Difficile da copiare'),
  ignota('Non so valutarla');

  const Robustezza(this.descrizione);

  final String descrizione;
}

/// Una tessera a 13,56 MHz, riconosciuta da come si presenta al lettore.
class Tessera {
  const Tessera({required this.atqa, required this.sak, required this.uid});

  final int atqa;
  final int sak;
  final List<int> uid;

  String get uidLeggibile =>
      uid.map((b) => b.toRadixString(16).padLeft(2, '0')).join(':');

  /// Gli UID di 4 byte che iniziano per 08 sono casuali: cambiano ogni volta.
  /// Vero se è una MIFARE Classic di cui possiamo provare a leggere i settori.
  bool get contenutoLeggibile => const {0x08, 0x09, 0x18}.contains(sak);

  bool get uidCasuale => uid.length == 4 && uid.first == 0x08;

  /// Sigle da AN10833 di NXP, che descrive come riconoscere i tipi dal SAK.
  String get tipo {
    if (_classic) return 'MIFARE Classic';
    if (sak == 0x00) return 'MIFARE Ultralight o NTAG';
    if (sak == 0x10 || sak == 0x11) return 'MIFARE Plus';
    if (_processore) {
      return atqa == 0x0344 ? 'Probabile MIFARE DESFire' : 'Tessera con chip';
    }
    return 'Tipo sconosciuto';
  }

  Robustezza get robustezza {
    if (_classic || sak == 0x00) return Robustezza.debole;
    if (sak == 0x10 || sak == 0x11 || _processore) return Robustezza.buona;
    return Robustezza.ignota;
  }

  String get spiegazione {
    if (_classic) {
      return 'La sua cifratura è stata violata anni fa: chi la avvicina a un '
          'lettore può copiarla. Alcune MIFARE Plus si presentano uguali.';
    }
    if (sak == 0x00) {
      return 'Di solito i dati si leggono senza chiave. Va bene per link e '
          'biglietti, non per aprire una porta.';
    }
    if (robustezza == Robustezza.buona) {
      return 'Il chip può dimostrare chi è senza rivelare le chiavi. Ma se il '
          'sistema guarda solo il numero della tessera, non serve a niente.';
    }
    return 'Il modo in cui si presenta non basta a capire che tessera è.';
  }

  // 0x08 da 1K, 0x18 da 4K, 0x09 Mini, 0x88 le vecchie Infineon da 1K.
  bool get _classic => const {0x08, 0x18, 0x09, 0x88}.contains(sak);

  // Il bit 0x20 indica che parla ISO 14443-4, come le carte bancarie.
  bool get _processore => sak & 0x20 != 0;
}
