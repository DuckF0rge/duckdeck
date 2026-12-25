import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import 'scanner.dart';

/// I dispositivi che l'utente ha riconosciuto, ognuno con la sua etichetta.
class Archivio {
  Archivio([Map<String, String>? noti]) : _noti = {...?noti};

  factory Archivio.daJson(String testo) => Archivio(
    (jsonDecode(testo) as Map<String, dynamic>).cast<String, String>(),
  );

  static const _voce = 'dispositivi_noti';

  /// Chiave del dispositivo -> etichetta scelta dall'utente.
  final Map<String, String> _noti;

  /// Legge l'archivio dalla memoria del telefono.
  static Future<Archivio> carica() async {
    final testo = await SharedPreferencesAsync().getString(_voce);
    return testo == null ? Archivio() : Archivio.daJson(testo);
  }

  /// Scrive l'archivio nella memoria del telefono.
  Future<void> salva() => SharedPreferencesAsync().setString(_voce, inJson());

  String inJson() => jsonEncode(_noti);

  /// L'etichetta del dispositivo, o null se non è conosciuto.
  String? etichetta(Dispositivo d) => _noti[d.chiave];

  /// I dispositivi non ancora conosciuti, escluso il telefono stesso.
  List<Dispositivo> nuovi(Iterable<Dispositivo> trovati, {String? mioIp}) => [
    for (final d in trovati)
      if (d.ip != mioIp && etichetta(d) == null) d,
  ];

  void ricorda(Dispositivo d, String etichetta) => _noti[d.chiave] = etichetta;

  void dimentica(Dispositivo d) => _noti.remove(d.chiave);
}
