import 'dart:async';

import 'package:shared_preferences/shared_preferences.dart';
import 'package:universal_ble/universal_ble.dart';

import 'protocollo.dart';

/// Il collegamento Bluetooth con la scheda ESP32.
class Esp32 {
  Esp32({
    required this.suAbbinamento,
    required this.suLed,
    required this.suCaduta,
  });

  static const _voce = 'scheda_esp32';

  /// Chiamata quando Android sta per chiedere il codice di abbinamento.
  final void Function() suAbbinamento;

  /// Chiamata quando la scheda comunica lo stato del LED.
  final void Function(bool acceso) suLed;

  /// Chiamata se il collegamento si interrompe senza averlo chiesto.
  final void Function() suCaduta;

  String? _id;
  StreamSubscription<bool>? _ascoltoLinea;
  StreamSubscription<List<int>>? _ascoltoStato;

  /// L'indirizzo della scheda abbinata, o null se non ce n'è una.
  static Future<String?> abbinata() =>
      SharedPreferencesAsync().getString(_voce);

  /// Scioglie l'abbinamento con la scheda ricordata.
  static Future<void> dimentica() async {
    final id = await abbinata();
    if (id != null) await UniversalBle.unpair(id);
    await SharedPreferencesAsync().remove(_voce);
  }

  /// Trova la scheda e si collega. Restituisce false se non la trova.
  ///
  /// La prima volta si abbina con il codice. Da lì in poi accetta solo quella
  /// scheda: un'altra che ne copia l'identificativo viene ignorata.
  Future<bool> collega() async {
    final id = await _trova(await abbinata());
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
      if (await UniversalBle.isPaired(id) != true) {
        suAbbinamento();
        await UniversalBle.pair(id, timeout: const Duration(seconds: 60));
      }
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
      await SharedPreferencesAsync().setString(_voce, id);
    } catch (_) {
      await scollega();
      rethrow;
    }
    return true;
  }

  /// Cerca una scheda che annuncia il nostro servizio. Se [conosciuta] non è
  /// null, accetta solo quella.
  Future<String?> _trova(String? conosciuta) async {
    final trovata = Completer<String?>();
    final ascolto = UniversalBle.scanStream.listen((d) {
      final giusta = conosciuta == null || d.deviceId == conosciuta;
      if (giusta &&
          !trovata.isCompleted &&
          d.services.contains(Protocollo.servizio)) {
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
