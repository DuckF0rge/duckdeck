import 'dart:async';

import 'package:universal_ble/universal_ble.dart';

class DispositivoBle {
  const DispositivoBle({required this.id, this.nome, this.segnale});

  /// L'indirizzo Bluetooth. Molti dispositivi lo cambiano di continuo per
  /// privacy, quindi non basta a riconoscerli nel tempo.
  final String id;
  final String? nome;

  /// Potenza del segnale in dBm: più è vicina a zero, più è forte.
  final int? segnale;

  /// Stima grossolana: muri, corpo e modello falsano molto la distanza.
  String get vicinanza {
    final dbm = segnale;
    if (dbm == null) return 'segnale sconosciuto';
    if (dbm >= -60) return 'molto vicino';
    if (dbm >= -80) return 'vicino';
    return 'lontano';
  }
}

/// Raccoglie gli annunci BLE, tenendo una sola voce per dispositivo.
class ElencoBle {
  final _perId = <String, DispositivoBle>{};

  int get quanti => _perId.length;

  /// Non tutti gli annunci contengono il nome: se manca, tiene l'ultimo visto.
  void aggiorna({required String id, String? nome, int? segnale}) {
    final prima = _perId[id];
    _perId[id] = DispositivoBle(
      id: id,
      nome: nome == null || nome.isEmpty ? prima?.nome : nome,
      segnale: segnale ?? prima?.segnale,
    );
  }

  /// Dal segnale più forte al più debole.
  List<DispositivoBle> get ordinati =>
      _perId.values.toList()
        ..sort((a, b) => (b.segnale ?? -999).compareTo(a.segnale ?? -999));
}

/// L'unico punto dell'app che parla con la libreria Bluetooth.
class ScannerBle {
  StreamSubscription<BleDevice>? _ascolto;

  /// Chiede i permessi ad Android. Lancia un'eccezione se vengono negati.
  Future<void> chiediPermessi() => UniversalBle.requestPermissions();

  Future<bool> acceso() async =>
      await UniversalBle.getBluetoothAvailabilityState() ==
      AvailabilityState.poweredOn;

  /// Avvia la ricerca: i risultati finiscono in [elenco] finché non si ferma.
  Future<void> avvia(ElencoBle elenco) async {
    await _ascolto?.cancel();
    _ascolto = UniversalBle.scanStream.listen(
      (d) => elenco.aggiorna(id: d.deviceId, nome: d.name, segnale: d.rssi),
    );
    await UniversalBle.startScan();
  }

  Future<void> ferma() async {
    await _ascolto?.cancel();
    _ascolto = null;
    await UniversalBle.stopScan();
  }
}
