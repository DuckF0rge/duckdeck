import 'dart:async';
import 'dart:typed_data';

import 'package:shared_preferences/shared_preferences.dart';
import 'package:universal_ble/universal_ble.dart';

import 'dump.dart';
import 'protocollo.dart';
import 'tessera.dart';

/// Il collegamento Bluetooth con la scheda ESP32.
class Esp32 {
  Esp32({
    required this.suAbbinamento,
    required this.suNuovoTentativo,
    required this.suLed,
    required this.suEsito,
    required this.suTessera,
    required this.suDump,
    required this.suRadio,
    required this.suCaduta,
  });

  static const _voce = 'scheda_esp32';
  static const _tentativi = 3;

  /// Chiamata quando Android sta per chiedere il codice di abbinamento.
  final void Function() suAbbinamento;

  /// Chiamata quando un tentativo fallisce e ne sta per partire un altro.
  final void Function() suNuovoTentativo;

  /// Chiamata quando la scheda comunica lo stato del LED.
  final void Function(bool acceso) suLed;

  /// Chiamata quando la scheda dice com'è andata la scrittura di un testo.
  final void Function(EsitoTesto) suEsito;

  /// Chiamata alla fine di una lettura, con la tessera se è stata trovata.
  final void Function(EsitoLettura, Tessera?) suTessera;

  /// Chiamata per ogni messaggio della lettura completa di una tessera.
  final void Function(MessaggioDump) suDump;

  /// Chiamata con l'esito della ricerca del modulo radio CC1101.
  final void Function(bool presente) suRadio;

  /// Chiamata se il collegamento si interrompe senza averlo chiesto.
  final void Function() suCaduta;

  String? _id;

  /// true solo a collegamento completato: prima, una caduta della linea la
  /// gestisce chi sta tentando di collegarsi.
  bool _pronta = false;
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

    // Se la linea è caduta da poco, Android può rifiutare il primo tentativo
    // perché sta ancora chiudendo quella vecchia: basta aspettare un attimo.
    for (var tentativo = 1; ; tentativo++) {
      // Un abbinamento fallito non si ripete da solo: chiederebbe di nuovo il
      // codice a chi l'ha appena sbagliato o rifiutato.
      final ripetibile = await UniversalBle.isPaired(id) == true;
      try {
        await _apri(id);
        return true;
      } catch (_) {
        await scollega();
        if (!ripetibile || tentativo == _tentativi) rethrow;
      }
      suNuovoTentativo();
      await Future<void>.delayed(Duration(seconds: tentativo));
    }
  }

  /// Un singolo tentativo. Se fallisce, chi chiama deve usare [scollega].
  Future<void> _apri(String id) async {
    _id = id;
    await UniversalBle.connect(id, timeout: const Duration(seconds: 10));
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
    await SharedPreferencesAsync().setString(_voce, id);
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
    _pronta = true;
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
    final esito = Protocollo.leggiEsito(dati);
    if (esito != null) suEsito(esito);
    final lettura = Protocollo.leggiTessera(dati);
    if (lettura != null) suTessera(lettura.$1, lettura.$2);
    if (dati.isNotEmpty && dati[0] == Protocollo.codiceDump) {
      final messaggio = leggiMessaggioDump(dati.sublist(1));
      if (messaggio != null) suDump(messaggio);
    }
    final radio = Protocollo.leggiRadio(dati);
    if (radio != null) suRadio(radio);
  }

  /// Chiede di accendere o spegnere. La conferma arriva da [suLed].
  Future<void> led(bool acceso) => _invia(Protocollo.comandoLed(acceso));

  /// Chiede di scrivere sul PC. Com'è andata lo dice [suEsito].
  Future<void> scrivi(String testo) => _invia(Protocollo.comandoTesto(testo));

  /// Chiede di leggere una tessera. Il risultato arriva da [suTessera].
  Future<void> leggiTessera() => _invia(Protocollo.comandoTessera());

  /// Chiede di leggere tutti i settori. I messaggi arrivano da [suDump].
  Future<void> leggiDump() => _invia(Protocollo.comandoDump());

  /// Chiede se il modulo radio CC1101 è collegato. Risponde [suRadio].
  Future<void> cercaModulo() => _invia(Protocollo.comandoCercaRadio());

  Future<void> _invia(Uint8List messaggio) async {
    final id = _id;
    if (id == null) return;
    await UniversalBle.write(
      id,
      Protocollo.servizio,
      Protocollo.comando,
      messaggio,
    );
  }

  void _caduta() {
    if (!_pronta) return;
    // Anche se la linea è già caduta, così Android libera subito le risorse.
    scollega().ignore();
    suCaduta();
  }

  Future<void> scollega() async {
    final id = _id;
    _chiudi();
    if (id != null) {
      await UniversalBle.disconnect(id, timeout: const Duration(seconds: 5));
    }
  }

  void _chiudi() {
    _id = null;
    _pronta = false;
    _ascoltoLinea?.cancel();
    _ascoltoStato?.cancel();
    _ascoltoLinea = null;
    _ascoltoStato = null;
  }
}
