import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

/// Un testo salvato, da far scrivere alla scheda.
class Frase {
  const Frase({required this.nome, required this.testo, this.invio = false});

  factory Frase.daJson(Map<String, dynamic> j) => Frase(
    nome: j['nome'] as String,
    testo: j['testo'] as String,
    invio: j['invio'] as bool,
  );

  final String nome;
  final String testo;

  /// Se premere Invio alla fine.
  final bool invio;

  /// Quello che la scheda deve digitare.
  String get daScrivere {
    final pulito = testo.replaceAll('\r\n', '\n');
    return invio ? '$pulito\n' : pulito;
  }

  Map<String, dynamic> inJson() => {
    'nome': nome,
    'testo': testo,
    'invio': invio,
  };
}

const _voce = 'frasi_tastiera';

List<Frase> frasiDaJson(String testo) => [
  for (final j in jsonDecode(testo) as List<dynamic>)
    Frase.daJson(j as Map<String, dynamic>),
];

String frasiInJson(List<Frase> frasi) =>
    jsonEncode([for (final f in frasi) f.inJson()]);

Future<List<Frase>> caricaFrasi() async {
  final testo = await SharedPreferencesAsync().getString(_voce);
  return testo == null ? [] : frasiDaJson(testo);
}

Future<void> salvaFrasi(List<Frase> frasi) =>
    SharedPreferencesAsync().setString(_voce, frasiInJson(frasi));
