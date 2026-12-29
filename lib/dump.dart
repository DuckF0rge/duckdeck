import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import 'tessera.dart';

/// Esito della lettura di un settore. L'ordine è quello del firmware.
enum EsitoSettore {
  letto('Letto'),
  nessunaChiave('Nessuna chiave nota'),
  erroreLettura('Errore di lettura');

  const EsitoSettore(this.descrizione);

  final String descrizione;
}

/// Un messaggio che la scheda invia durante la lettura completa di una tessera.
sealed class MessaggioDump {
  const MessaggioDump();
}

class HeaderSettore extends MessaggioDump {
  const HeaderSettore(this.settore, this.esito, this.keyType, this.keyIndex);

  final int settore;
  final EsitoSettore esito;
  final int keyType; // 0 = chiave A, 1 = chiave B, 0xff se non letto
  final int keyIndex;
}

class BloccoDump extends MessaggioDump {
  const BloccoDump(this.settore, this.blocco, this.dati);

  final int settore;
  final int blocco;
  final List<int> dati; // 16 byte
}

class DumpFinito extends MessaggioDump {
  const DumpFinito(this.totali, this.letti);

  final int totali;
  final int letti;
}

class DumpErrore extends MessaggioDump {
  const DumpErrore(this.motivo);

  final String motivo;
}

const _motiviErrore = {
  0: 'Nessuna tessera vicino al lettore',
  1: 'Non è una MIFARE Classic: non se ne legge il contenuto',
  2: 'Lettore RC522 non trovato: controlla i fili',
};

/// Interpreta un messaggio di lettura, o null se non è nel formato previsto.
/// Il primo byte (codice 0x04) l'ha già tolto chi chiama.
MessaggioDump? leggiMessaggioDump(List<int> corpo) {
  if (corpo.isEmpty) return null;
  switch (corpo[0]) {
    case 0x00:
      if (corpo.length < 5) return null;
      if (corpo[2] >= EsitoSettore.values.length) return null;
      return HeaderSettore(
        corpo[1],
        EsitoSettore.values[corpo[2]],
        corpo[3],
        corpo[4],
      );
    case 0x01:
      if (corpo.length != 19) return null;
      return BloccoDump(corpo[1], corpo[2], corpo.sublist(3));
    case 0x02:
      if (corpo.length < 3) return null;
      return DumpFinito(corpo[1], corpo[2]);
    case 0x03:
      if (corpo.length < 2) return null;
      return DumpErrore(_motiviErrore[corpo[1]] ?? 'Errore sconosciuto');
    default:
      return null;
  }
}

/// Un settore letto, con i suoi blocchi (quelli arrivati).
class SettoreDump {
  const SettoreDump({
    required this.settore,
    required this.esito,
    required this.keyType,
    required this.keyIndex,
    required this.blocchi,
  });

  factory SettoreDump.daJson(Map<String, dynamic> j) => SettoreDump(
    settore: j['settore'] as int,
    esito: EsitoSettore.values[j['esito'] as int],
    keyType: j['keyType'] as int,
    keyIndex: j['keyIndex'] as int,
    blocchi: {
      for (final e in (j['blocchi'] as Map<String, dynamic>).entries)
        int.parse(e.key): (e.value as List<dynamic>).cast<int>(),
    },
  );

  final int settore;
  final EsitoSettore esito;
  final int keyType;
  final int keyIndex;
  final Map<int, List<int>> blocchi; // numero blocco -> 16 byte

  String get chiave => keyType > 1 ? '—' : 'chiave ${keyType == 0 ? 'A' : 'B'}';

  Map<String, dynamic> inJson() => {
    'settore': settore,
    'esito': esito.index,
    'keyType': keyType,
    'keyIndex': keyIndex,
    'blocchi': {for (final e in blocchi.entries) '${e.key}': e.value},
  };
}

/// Il contenuto letto da una tessera, pronto da mostrare o salvare.
class Dump {
  const Dump({
    required this.uid,
    required this.sak,
    required this.atqa,
    required this.quando,
    required this.settori,
    required this.totali,
    required this.letti,
  });

  factory Dump.daJson(Map<String, dynamic> j) => Dump(
    uid: (j['uid'] as List<dynamic>).cast<int>(),
    sak: j['sak'] as int,
    atqa: j['atqa'] as int,
    quando: DateTime.parse(j['quando'] as String),
    settori: [
      for (final s in j['settori'] as List<dynamic>)
        SettoreDump.daJson(s as Map<String, dynamic>),
    ],
    totali: j['totali'] as int,
    letti: j['letti'] as int,
  );

  final List<int> uid;
  final int sak;
  final int atqa;
  final DateTime quando;
  final List<SettoreDump> settori;
  final int totali;
  final int letti;

  /// Ricostruisce la tessera, per riusarne tipo e robustezza.
  Tessera get tessera => Tessera(atqa: atqa, sak: sak, uid: uid);

  /// Quanti settori sono arrivati davvero, per accorgersi di messaggi persi.
  bool get completo => settori.length == totali;

  Map<String, dynamic> inJson() => {
    'uid': uid,
    'sak': sak,
    'atqa': atqa,
    'quando': quando.toIso8601String(),
    'settori': [for (final s in settori) s.inJson()],
    'totali': totali,
    'letti': letti,
  };
}

/// Mette insieme i messaggi della scheda in un unico [Dump].
class CostruttoreDump {
  final _header = <int, HeaderSettore>{};
  final _blocchi = <int, Map<int, List<int>>>{};

  int get settoriArrivati => _header.length;

  void aggiungi(MessaggioDump m) {
    if (m is HeaderSettore) {
      _header[m.settore] = m;
    } else if (m is BloccoDump) {
      (_blocchi[m.settore] ??= {})[m.blocco] = m.dati;
    }
  }

  Dump costruisci(Tessera t, DumpFinito fine) {
    final numeri = _header.keys.toList()..sort();
    return Dump(
      uid: t.uid,
      sak: t.sak,
      atqa: t.atqa,
      quando: DateTime.now(),
      totali: fine.totali,
      letti: fine.letti,
      settori: [
        for (final n in numeri)
          SettoreDump(
            settore: n,
            esito: _header[n]!.esito,
            keyType: _header[n]!.keyType,
            keyIndex: _header[n]!.keyIndex,
            blocchi: _blocchi[n] ?? {},
          ),
      ],
    );
  }
}

const _voce = 'dump_tessere';

List<Dump> dumpDaJson(String testo) => [
  for (final j in jsonDecode(testo) as List<dynamic>)
    Dump.daJson(j as Map<String, dynamic>),
];

String dumpInJson(List<Dump> dumps) =>
    jsonEncode([for (final d in dumps) d.inJson()]);

Future<List<Dump>> caricaDump() async {
  final testo = await SharedPreferencesAsync().getString(_voce);
  return testo == null ? [] : dumpDaJson(testo);
}

/// Aggiunge un dump in cima a quelli salvati e restituisce la lista nuova.
Future<List<Dump>> salvaDump(Dump dump) async {
  final tutti = [dump, ...await caricaDump()];
  await SharedPreferencesAsync().setString(_voce, dumpInJson(tutti));
  return tutti;
}

Future<void> scriviDump(List<Dump> dumps) =>
    SharedPreferencesAsync().setString(_voce, dumpInJson(dumps));
