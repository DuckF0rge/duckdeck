import 'dart:async';

import 'package:universal_ble/universal_ble.dart';

import 'protocollo.dart';

/// Il collegamento Bluetooth con la scheda ESP32.
class Esp32 {
  Esp32({required this.suLed, required this.suCaduta});

  /// Chiamata quando la scheda comunica lo stato del LED.
  final void Function(bool acceso) suLed;

  /// Chiamata se il collegamento si interrompe senza averlo chiesto.
  final void Function() suCaduta;

  String? _id;
  StreamSubscription<bool>? _ascoltoLinea;
  StreamSubscription<List<int>>? _ascoltoStato;

  /// Trova la scheda e si collega. Restituisce false se non la trova.
  Future<bool> collega() async {
    final id = await _trova();
    if (id == null) return false;

    await UniversalBle.connect(id, timeout: const Duration(seconds: 15));
    _id = id;
    try {
      _ascoltoLinea = UniversalBle.connectionStream(id).listen((collegata) {
        if (!collegata) _caduta();
      });
      await UniversalBle.discoverServices(
        id,
        // Android ricorda i servizi della scheda anche se il firmware cambia.
        platformConfig: DiscoverServicesPlatformConfig(
          android: AndroidDiscoverServicesOptions(clearGattCache: true),
        ),
      );
      _ascoltoStato = UniversalBle.characteristicValueStream(
        id,
        Protocollo.stato,
      ).listen(_ricevi);
      await UniversalBle.subscribeNotifications(
        id,
        Protocollo.servizio,
        Protocollo.stato,
      );
      _ricevi(
        await UniversalBle.read(id, Protocollo.servizio, Protocollo.stato),
      );
    } catch (_) {
      await scollega();
      rethrow;
    }
    return true;
  }

  /// Cerca una scheda che annuncia il nostro servizio.
  Future<String?> _trova() async {
    final trovata = Completer<String?>();
    final ascolto = UniversalBle.scanStream.listen((d) {
      if (!trovata.isCompleted && d.services.contains(Protocollo.servizio)) {
        trovata.complete(d.deviceId);
      }
    });
    try {
      // Android ha una sola scansione per app: chiude quella dell'elenco.
      await UniversalBle.stopScan();
      await UniversalBle.startScan(
        scanFilter: ScanFilter(withServices: [Protocollo.servizio]),
        platformConfig: PlatformConfig(
          android: AndroidOptions(scanMode: AndroidScanMode.lowLatency),
        ),
      );
      return await trovata.future.timeout(
        const Duration(seconds: 10),
        onTimeout: () => null,
      );
    } finally {
      await ascolto.cancel();
      await UniversalBle.stopScan();
    }
  }

  void _ricevi(List<int> dati) {
    final acceso = Protocollo.leggiLed(dati);
    if (acceso != null) suLed(acceso);
  }

  /// Chiede di accendere o spegnere. La conferma arriva da [suLed].
  Future<void> led(bool acceso) async {
    final id = _id;
    if (id == null) return;
    await UniversalBle.write(
      id,
      Protocollo.servizio,
      Protocollo.comando,
      Protocollo.comandoLed(acceso),
    );
  }

  void _caduta() {
    if (_id == null) return;
    _chiudi();
    suCaduta();
  }

  Future<void> scollega() async {
    final id = _id;
    _chiudi();
    if (id != null) await UniversalBle.disconnect(id);
  }

  void _chiudi() {
    _id = null;
    _ascoltoLinea?.cancel();
    _ascoltoStato?.cancel();
    _ascoltoLinea = null;
    _ascoltoStato = null;
  }
}
