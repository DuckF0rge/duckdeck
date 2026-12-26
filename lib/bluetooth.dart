import 'dart:async';

import 'package:universal_ble/universal_ble.dart';

import 'tracker.dart';

class DispositivoBle {
  const DispositivoBle({
    required this.id,
    this.nome,
    this.segnale,
    this.tracker,
  });

  /// L'indirizzo Bluetooth. Molti dispositivi lo cambiano di continuo per
  /// privacy, quindi non basta a riconoscerli nel tempo.
  final String id;
  final String? nome;

  /// Potenza del segnale in dBm: più è vicina a zero, più è forte.
  final int? segnale;

  /// Valorizzato se l'annuncio è quello tipico di un localizzatore.
  final Tracker? tracker;

  String get titolo => nome ?? tracker?.tipo ?? 'Senza nome';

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

  /// Quanti possibili localizzatori ci sono.
  int get tracker => _perId.values.where((d) => d.tracker != null).length;

  /// Non tutti gli annunci contengono il nome: se manca, tiene l'ultimo visto.
  void aggiorna({
    required String id,
    String? nome,
    int? segnale,
    Tracker? tracker,
  }) {
    final prima = _perId[id];
    _perId[id] = DispositivoBle(
      id: id,
      nome: nome == null || nome.isEmpty ? prima?.nome : nome,
      segnale: segnale ?? prima?.segnale,
      tracker: tracker ?? prima?.tracker,
    );
  }

  /// Prima i possibili localizzatori, poi dal segnale più forte al più debole.
  List<DispositivoBle> get ordinati =>
      _perId.values.toList()
        ..sort(_confronta);

  static int _confronta(DispositivoBle a, DispositivoBle b) {
    if ((a.tracker == null) != (b.tracker == null)) {
      return a.tracker != null ? -1 : 1;
    }
    return (b.segnale ?? -999).compareTo(a.segnale ?? -999);
  }
}

/// L'unico punto dell'app che parla con la libreria Bluetooth.
class ScannerBle {
  StreamSubscription<BleDevice>? _ascolto;

  /// Chiede i permessi ad Android. Lancia un'eccezione se vengono negati.
  Future<void> chiediPermessi() => UniversalBle.requestPermissions();

  Future<bool> acceso() async =>
      await UniversalBle.getBluetoothAvailabilityState() ==
      AvailabilityState.poweredOn;

  /// Avvia la ricerca e chiama [suAnnuncio] a ogni annuncio ricevuto.
  Future<void> avvia(void Function(DispositivoBle) suAnnuncio) async {
    await _ascolto?.cancel();
    _ascolto = UniversalBle.scanStream.listen(
      (d) => suAnnuncio(
        DispositivoBle(
          id: d.deviceId,
          nome: d.name,
          segnale: d.rssi,
          tracker: riconosciTracker(
            produttore: {
              for (final m in d.manufacturerDataList) m.companyId: m.payload,
            },
            datiServizio: d.serviceData,
            servizi: d.services,
          ),
        ),
      ),
    );
    // Ascolto continuo: consuma di più, ma il segnale si aggiorna in fretta.
    await UniversalBle.startScan(
      platformConfig: PlatformConfig(
        android: AndroidOptions(scanMode: AndroidScanMode.lowLatency),
      ),
    );
  }

  Future<void> ferma() async {
    await _ascolto?.cancel();
    _ascolto = null;
    await UniversalBle.stopScan();
  }
}
