import 'package:material_ui/material_ui.dart';

import 'bluetooth.dart';
import 'elenco_frasi.dart';
import 'dump.dart';
import 'esp32.dart';
import 'frasi.dart';
import 'pagina_dump.dart';
import 'pagina_dump_salvati.dart';
import 'protocollo.dart';
import 'riquadro_tessera.dart';
import 'tessera.dart';

enum _Fase { scollegata, attesa, collegata }

/// Scheda "ESP32": si collega alla scheda e ne comanda il LED.
class PaginaEsp32 extends StatefulWidget {
  const PaginaEsp32({super.key});

  @override
  State<PaginaEsp32> createState() => _PaginaEsp32State();
}

class _PaginaEsp32State extends State<PaginaEsp32> {
  final _bluetooth = ScannerBle();
  late final _scheda = Esp32(
    suAbbinamento: () => _passa(
      _Fase.attesa,
      'Scrivi il codice che compare nel monitor seriale della scheda',
    ),
    suNuovoTentativo: () =>
        _passa(_Fase.attesa, 'La scheda non risponde ancora, riprovo...'),
    suLed: (acceso) {
      if (mounted) setState(() => _led = acceso);
    },
    suEsito: (esito) {
      if (!mounted) return;
      setState(() => _scrive = false);
      _avvisa(esito.descrizione);
    },
    suDump: _suMessaggioDump,
    suRadio: (presente) {
      if (!mounted) return;
      setState(() {
        _radioInCorso = false;
        _radioPresente = presente;
      });
    },
    suTessera: (esito, tessera) {
      if (!mounted) return;
      setState(() {
        _legge = false;
        _tessera = tessera;
      });
      if (tessera == null) _avvisa(esito.descrizione);
    },
    suCaduta: () => _passa(_Fase.scollegata, 'Collegamento interrotto'),
  );

  _Fase _fase = _Fase.scollegata;
  String _messaggio = 'Accendi la ESP32 e premi Collega';
  bool _led = false;
  bool _abbinata = false;

  /// true da quando si tocca un testo a quando la scheda risponde.
  bool _scrive = false;

  /// true da quando si preme Leggi a quando la scheda risponde.
  bool _legge = false;
  Tessera? _tessera;

  /// Attivo durante la lettura completa dei settori.
  CostruttoreDump? _costruttore;
  int _settoriLetti = 0;

  /// Ricerca del modulo radio: null = mai cercato, poi presente/assente.
  bool? _radioPresente;
  bool _radioInCorso = false;

  @override
  void initState() {
    super.initState();
    _controllaAbbinata();
  }

  Future<void> _controllaAbbinata() async {
    final id = await Esp32.abbinata();
    if (mounted) setState(() => _abbinata = id != null);
  }

  Future<void> _dimentica() async {
    try {
      await Esp32.dimentica();
      _passa(_Fase.scollegata, 'Scheda dimenticata: al prossimo collegamento '
          'servirà il codice');
    } catch (e) {
      _passa(_Fase.scollegata, 'Non sono riuscito a dimenticarla: $e');
    }
    await _controllaAbbinata();
  }

  @override
  void dispose() {
    _scheda.scollega().ignore();
    super.dispose();
  }

  void _passa(_Fase fase, String messaggio) {
    if (!mounted) return;
    setState(() {
      _fase = fase;
      _scrive = false;
      _legge = false;
      _costruttore = null;
      _radioInCorso = false;
      _messaggio = messaggio;
    });
  }

  Future<void> _collega() async {
    _passa(_Fase.attesa, 'Cerco la scheda...');
    try {
      await _bluetooth.chiediPermessi();
      if (!await _bluetooth.acceso()) {
        _passa(_Fase.scollegata, 'Accendi il Bluetooth e riprova');
        return;
      }
      if (await _scheda.collega()) {
        _passa(_Fase.collegata, 'Collegata e protetta');
        await _controllaAbbinata();
      } else {
        _passa(
          _Fase.scollegata,
          'Scheda non trovata. È accesa? La Posizione del telefono è attiva?',
        );
      }
    } catch (e) {
      _passa(
        _Fase.scollegata,
        'Collegamento non riuscito. Controlla che la scheda sia accesa e '
        'riprova ($e)',
      );
    }
  }

  Future<void> _scollega() async {
    _passa(_Fase.attesa, 'Scollego...');
    await _scheda.scollega();
    _passa(_Fase.scollegata, 'Scollegata');
  }

  Future<void> _comanda(bool acceso) async {
    try {
      await _scheda.led(acceso);
    } catch (e) {
      if (mounted) setState(() => _messaggio = 'Comando non riuscito: $e');
    }
  }

  Future<void> _scrivi(Frase frase) async {
    final errore = Protocollo.erroreTesto(frase.daScrivere);
    if (errore != null) {
      _avvisa(errore);
      return;
    }
    setState(() => _scrive = true);
    try {
      await _scheda.scrivi(frase.daScrivere);
    } catch (e) {
      if (!mounted) return;
      setState(() => _scrive = false);
      _avvisa('Invio non riuscito: $e');
    }
  }

  Future<void> _cercaModulo() async {
    setState(() {
      _radioInCorso = true;
      _radioPresente = null;
    });
    try {
      await _scheda.cercaModulo();
    } catch (e) {
      if (!mounted) return;
      setState(() => _radioInCorso = false);
      _avvisa('Ricerca non riuscita: $e');
    }
  }

  Future<void> _leggiContenuto() async {
    setState(() {
      _costruttore = CostruttoreDump();
      _settoriLetti = 0;
    });
    try {
      await _scheda.leggiDump();
    } catch (e) {
      if (!mounted) return;
      setState(() => _costruttore = null);
      _avvisa('Lettura non riuscita: $e');
    }
  }

  void _suMessaggioDump(MessaggioDump m) {
    final costruttore = _costruttore;
    if (costruttore == null || !mounted) return;
    if (m is DumpErrore) {
      setState(() => _costruttore = null);
      _avvisa(m.motivo);
      return;
    }
    if (m is DumpFinito) {
      final tessera = _tessera;
      setState(() => _costruttore = null);
      if (tessera == null) return;
      final dump = costruttore.costruisci(tessera, m);
      Navigator.push(
        context,
        MaterialPageRoute<void>(
          builder: (_) => PaginaDump(dump: dump, suSalva: () => salvaDump(dump)),
        ),
      );
      return;
    }
    setState(() {
      costruttore.aggiungi(m);
      _settoriLetti = costruttore.settoriArrivati;
    });
  }

  Future<void> _leggi() async {
    setState(() {
      _legge = true;
      _tessera = null;
    });
    try {
      await _scheda.leggiTessera();
    } catch (e) {
      if (!mounted) return;
      setState(() => _legge = false);
      _avvisa('Lettura non riuscita: $e');
    }
  }

  void _avvisa(String testo) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(testo)));
  }

  @override
  Widget build(BuildContext context) {
    final collegata = _fase == _Fase.collegata;

    return Scaffold(
      appBar: AppBar(title: const Text('DuckDeck · ESP32')),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 88),
        children: [
          ListTile(
            leading: Icon(collegata ? Icons.link : Icons.link_off),
            title: Text(_messaggio),
          ),
          if (_fase == _Fase.attesa) const LinearProgressIndicator(),
          SwitchListTile(
            secondary: Icon(_led ? Icons.lightbulb : Icons.lightbulb_outline),
            title: const Text('LED della scheda'),
            // Si sposta solo quando la scheda conferma, non quando si tocca.
            value: collegata && _led,
            onChanged: collegata ? _comanda : null,
          ),
          RiquadroTessera(
            tessera: _tessera,
            inLettura: _legge,
            suLeggi: collegata && !_legge ? _leggi : null,
            inDump: _costruttore != null,
            settoriLetti: _settoriLetti,
            suLeggiContenuto:
                collegata && _costruttore == null ? _leggiContenuto : null,
          ),
          ListTile(
            leading: const Icon(Icons.badge),
            title: const Text('Tessere salvate'),
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute<void>(
                builder: (_) => const PaginaDumpSalvati(),
              ),
            ),
          ),
          ListTile(
            leading: const Icon(Icons.radio),
            title: const Text('Radio 433 MHz'),
            subtitle: Text(switch (_radioPresente) {
              null => 'Verifica che il modulo CC1101 sia collegato',
              true => 'Modulo CC1101 trovato',
              false => 'Modulo non trovato: controlla i collegamenti',
            }),
            trailing: _radioInCorso
                ? const SizedBox(
                    width: 24,
                    height: 24,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : FilledButton.tonal(
                    onPressed: collegata ? _cercaModulo : null,
                    child: const Text('Cerca modulo'),
                  ),
          ),
          ElencoFrasi(suScrivi: collegata && !_scrive ? _scrivi : null),
          if (_abbinata)
            ListTile(
              leading: const Icon(Icons.phonelink_erase),
              title: const Text('Dimentica la scheda'),
              subtitle: const Text('Per abbinarne un\'altra o ricominciare'),
              enabled: _fase == _Fase.scollegata,
              onTap: _dimentica,
            ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        heroTag: null,
        onPressed: switch (_fase) {
          _Fase.scollegata => _collega,
          _Fase.attesa => null,
          _Fase.collegata => _scollega,
        },
        icon: Icon(collegata ? Icons.link_off : Icons.link),
        label: Text(collegata ? 'Scollega' : 'Collega'),
      ),
    );
  }
}
