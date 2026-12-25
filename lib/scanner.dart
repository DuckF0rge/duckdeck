import 'dart:io';
import 'dart:math';

/// Porte che controlliamo su ogni dispositivo, con il nome del servizio.
const Map<int, String> porteNote = {
  21: 'FTP',
  22: 'SSH',
  23: 'Telnet',
  53: 'DNS',
  80: 'Web (HTTP)',
  139: 'NetBIOS',
  443: 'Web (HTTPS)',
  445: 'File condivisi (SMB)',
  554: 'Video (RTSP)',
  631: 'Stampante (IPP)',
  1883: 'MQTT senza TLS',
  3389: 'Desktop remoto (RDP)',
  5555: 'ADB via rete',
  8080: 'Web alternativo',
  8883: 'MQTT con TLS',
  9100: 'Stampante (RAW)',
  62078: 'Sincronizzazione Apple',
};

/// Servizi che, se aperti, meritano un controllo.
const Set<int> porteDaControllare = {21, 23, 1883, 5555};

enum StatoPorta { aperta, chiusa, silenzio }

class Dispositivo {
  Dispositivo({required this.ip, required this.porteAperte, this.nome});

  final String ip;
  final String? nome;
  final List<int> porteAperte;

  /// Come riconosciamo il dispositivo tra una scansione e l'altra: dal nome
  /// se c'è, altrimenti dall'IP (che però il router può riassegnare).
  String get chiave => nome != null ? 'nome:$nome' : 'ip:$ip';
}

class ScannerRete {
  /// IP del telefono sul Wi-Fi. Restituisce null se il Wi-Fi non è attivo,
  /// così non scansioniamo per sbaglio la rete mobile.
  Future<String?> ipLocale() async {
    final interfacce = await NetworkInterface.list(
      type: InternetAddressType.IPv4,
    );
    for (final i in interfacce) {
      if (i.name.startsWith('wlan')) return i.addresses.first.address;
    }
    return null;
  }

  /// Scansiona i 254 indirizzi della rete (si assume una /24, tipica di casa),
  /// a blocchi di 16 per non intasare telefono e router.
  Stream<Dispositivo> scansiona(
    String mioIp,
    void Function(double) progresso,
  ) async* {
    final base = mioIp.substring(0, mioIp.lastIndexOf('.') + 1);
    const blocco = 16;

    for (var inizio = 1; inizio <= 254; inizio += blocco) {
      final fine = min(inizio + blocco - 1, 254);
      final risultati = await Future.wait([
        for (var n = inizio; n <= fine; n++) _controlla('$base$n'),
      ]);
      for (final d in risultati) {
        if (d != null) yield d;
      }
      progresso(fine / 254);
    }
  }

  /// Un dispositivo esiste se risponde al ping o a una qualsiasi porta.
  Future<Dispositivo?> _controlla(String ip) async {
    final porte = porteNote.keys.toList();
    final ping = _ping(ip);
    final stati = await Future.wait(porte.map((p) => _provaPorta(ip, p)));

    final rispondePing = await ping;
    final rispondePorte = stati.any((s) => s != StatoPorta.silenzio);
    if (!rispondePing && !rispondePorte) return null;

    return Dispositivo(
      ip: ip,
      nome: await _nome(ip),
      porteAperte: [
        for (var i = 0; i < porte.length; i++)
          if (stati[i] == StatoPorta.aperta) porte[i],
      ],
    );
  }

  Future<bool> _ping(String ip) async {
    try {
      final r = await Process.run(
        '/system/bin/ping',
        ['-c', '1', '-W', '1', ip],
      );
      return r.exitCode == 0;
    } on ProcessException {
      return false;
    }
  }

  Future<StatoPorta> _provaPorta(String ip, int porta) async {
    try {
      final socket = await Socket.connect(
        ip,
        porta,
        timeout: const Duration(milliseconds: 700),
      );
      socket.destroy();
      return StatoPorta.aperta;
    } on SocketException catch (e) {
      // 111 = connessione rifiutata: porta chiusa, ma il dispositivo c'è.
      return e.osError?.errorCode == 111
          ? StatoPorta.chiusa
          : StatoPorta.silenzio;
    }
  }

  /// Nome del dispositivo, se il router lo conosce (DNS inverso).
  Future<String?> _nome(String ip) async {
    try {
      final r = await InternetAddress(ip)
          .reverse()
          .timeout(const Duration(seconds: 2));
      return r.host == ip ? null : r.host;
    } catch (_) {
      return null;
    }
  }
}
