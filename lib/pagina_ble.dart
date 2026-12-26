import 'dart:async';

import 'package:material_ui/material_ui.dart';

import 'bluetooth.dart';
import 'pagina_cerca.dart';

/// Scheda "Bluetooth": i dispositivi BLE nelle vicinanze.
class PaginaBle extends StatefulWidget {
  const PaginaBle({super.key});

  @override
  State<PaginaBle> createState() => _PaginaBleState();
}

class _PaginaBleState extends State<PaginaBle> {
  static const _durata = 20;

  final _scanner = ScannerBle();
  var _elenco = ElencoBle();

  String _messaggio = 'Premi Cerca per vedere cosa trasmette intorno a te';
  bool _inCorso = false;

  /// Aggiorna la lista una volta al secondo: gli annunci sono centinaia, e
  /// ridisegnare a ognuno renderebbe la lista illeggibile.
  Timer? _orologio;

  @override
  void dispose() {
    if (_orologio != null) {
      _orologio?.cancel();
      _scanner.ferma().ignore();
    }
    super.dispose();
  }

  Future<void> _avvia() async {
    setState(() {
      _inCorso = true;
      _elenco = ElencoBle();
      _messaggio = 'Avvio la ricerca...';
    });

    try {
      await _scanner.chiediPermessi();
    } catch (e) {
      _concludi('Permesso negato: Android lo richiede per la ricerca ($e)');
      return;
    }

    try {
      if (!await _scanner.acceso()) {
        _concludi('Accendi il Bluetooth e riprova');
        return;
      }
      await _scanner.avvia(
        (a) => _elenco.aggiorna(
          id: a.id,
          nome: a.nome,
          segnale: a.segnale,
          tracker: a.tracker,
        ),
      );
    } catch (e) {
      _concludi('Errore: $e');
      return;
    }

    if (!mounted) {
      _scanner.ferma().ignore();
      return;
    }
    setState(() {
      _messaggio = 'Ricerca in corso...';
      _orologio = Timer.periodic(const Duration(seconds: 1), (t) {
        if (t.tick >= _durata) {
          _ferma();
        } else {
          setState(() {});
        }
      });
    });
  }

  Future<void> _ferma() async {
    _orologio?.cancel();
    setState(() => _orologio = null);
    try {
      await _scanner.ferma();
    } catch (e) {
      _concludi('Errore nel fermare la ricerca: $e');
      return;
    }
    _concludi(
      _elenco.quanti == 0
          ? 'Nessun dispositivo. Controlla che la Posizione del telefono sia '
                'attiva e riprova tra mezzo minuto'
          : 'Trovati ${_elenco.quanti} dispositivi',
    );
  }

  /// Apre la ricerca guidata. Prima ferma la scansione della lista, perché
  /// Android ne condivide una sola per tutta l'app.
  Future<void> _cerca(DispositivoBle d) async {
    if (_orologio != null) await _ferma();
    if (!mounted) return;
    await Navigator.push(
      context,
      MaterialPageRoute<void>(builder: (_) => PaginaCerca(dispositivo: d)),
    );
  }

  void _concludi(String messaggio) {
    if (!mounted) return;
    setState(() {
      _inCorso = false;
      _messaggio = messaggio;
    });
  }

  @override
  Widget build(BuildContext context) {
    final dispositivi = _elenco.ordinati;
    final attiva = _orologio != null;

    return Scaffold(
      appBar: AppBar(title: const Text('DuckDeck · Bluetooth')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: Text(_messaggio),
          ),
          if (_inCorso) const LinearProgressIndicator(),
          if (_elenco.tracker > 0)
            ListTile(
              leading: const Icon(Icons.warning_amber, color: Colors.orange),
              title: Text('Possibili localizzatori: ${_elenco.tracker}'),
              subtitle: const Text(
                'Sono qui vicino, non è detto che ti stiano seguendo',
              ),
            ),
          Expanded(
            child: ListView.builder(
              padding: const EdgeInsets.only(bottom: 88),
              itemCount: dispositivi.length,
              itemBuilder: (context, i) => _riga(dispositivi[i]),
            ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        heroTag: null,
        onPressed: attiva ? _ferma : (_inCorso ? null : _avvia),
        icon: Icon(attiva ? Icons.stop : Icons.bluetooth_searching),
        label: Text(attiva ? 'Ferma' : (_inCorso ? 'Attendi' : 'Cerca')),
      ),
    );
  }

  Widget _riga(DispositivoBle d) {
    final segnale = d.segnale;
    final tracker = d.tracker;
    return ListTile(
      leading: tracker == null
          ? const Icon(Icons.bluetooth)
          : const Icon(Icons.my_location, color: Colors.orange),
      title: Text(d.titolo),
      subtitle: Text(
        tracker == null
            ? '${d.id}\n${d.vicinanza}'
            : '${tracker.tipo}, ${tracker.stato}\n${d.vicinanza}',
      ),
      isThreeLine: true,
      trailing: segnale == null ? null : Text('$segnale dBm'),
      onTap: () => _cerca(d),
    );
  }
}
