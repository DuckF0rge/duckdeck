import 'package:material_ui/material_ui.dart';

import 'archivio.dart';
import 'scanner.dart';

void main() => runApp(const DuckDeck());

class DuckDeck extends StatelessWidget {
  const DuckDeck({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'DuckDeck',
      theme: ThemeData(
        colorSchemeSeed: Colors.amber,
        brightness: Brightness.dark,
      ),
      home: const PaginaRete(),
    );
  }
}

class PaginaRete extends StatefulWidget {
  const PaginaRete({super.key});

  @override
  State<PaginaRete> createState() => _PaginaReteState();
}

class _PaginaReteState extends State<PaginaRete> {
  final _scanner = ScannerRete();
  final _trovati = <Dispositivo>[];

  String _messaggio = 'Premi Scansiona per cercare sul tuo Wi-Fi';
  String? _mioIp;
  Archivio? _archivio;
  double _progresso = 0;
  bool _inCorso = false;

  @override
  void initState() {
    super.initState();
    _caricaArchivio();
  }

  Future<void> _caricaArchivio() async {
    try {
      final archivio = await Archivio.carica();
      if (mounted) setState(() => _archivio = archivio);
    } catch (e) {
      if (mounted) {
        setState(() => _messaggio = 'Dispositivi salvati non leggibili: $e');
      }
    }
  }

  Future<void> _modifica(Dispositivo d, Archivio archivio) async {
    final etichetta = archivio.etichetta(d);
    final scelta = await showDialog<String>(
      context: context,
      builder: (_) => FinestraEtichetta(
        iniziale: etichetta ?? d.nome ?? '',
        conosciuto: etichetta != null,
      ),
    );
    if (scelta == null || !mounted) return;

    setState(() {
      if (scelta.isEmpty) {
        archivio.dimentica(d);
      } else {
        archivio.ricorda(d, scelta);
      }
    });
    await _salva(archivio);
  }

  /// Utile al primo avvio, quando tutta la casa risulta nuova.
  Future<void> _ricordaTutti(
    List<Dispositivo> nuovi,
    Archivio archivio,
  ) async {
    final conferma = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Segnare ${nuovi.length} dispositivi come conosciuti?'),
        content: const Text(
          'Fallo solo se li riconosci tutti: non verranno più segnalati.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Annulla'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Conferma'),
          ),
        ],
      ),
    );
    if (conferma != true || !mounted) return;

    setState(() {
      for (final d in nuovi) {
        archivio.ricorda(d, d.nome ?? d.ip);
      }
    });
    await _salva(archivio);
  }

  Future<void> _salva(Archivio archivio) async {
    try {
      await archivio.salva();
    } catch (e) {
      if (mounted) setState(() => _messaggio = 'Salvataggio non riuscito: $e');
    }
  }

  Future<void> _avvia() async {
    setState(() {
      _inCorso = true;
      _progresso = 0;
      _trovati.clear();
      _messaggio = 'Cerco la rete...';
    });

    try {
      final ip = await _scanner.ipLocale();
      if (!mounted) return;
      if (ip == null) {
        setState(() => _messaggio = 'Collega il telefono a un Wi-Fi');
        return;
      }
      setState(() {
        _mioIp = ip;
        _messaggio = 'Scansione in corso...';
      });

      final risultati = _scanner.scansiona(ip, (p) {
        if (mounted) setState(() => _progresso = p);
      });
      await for (final d in risultati) {
        if (!mounted) return;
        setState(() => _trovati.add(d));
      }
      if (!mounted) return;
      setState(() => _messaggio = 'Trovati ${_trovati.length} dispositivi');
    } catch (e) {
      if (mounted) setState(() => _messaggio = 'Errore: $e');
    } finally {
      if (mounted) setState(() => _inCorso = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final archivio = _archivio;
    final nuovi =
        archivio?.nuovi(_trovati, mioIp: _mioIp) ?? const <Dispositivo>[];
    // I nuovi in cima, poi tutti gli altri.
    final ordinati = [
      ...nuovi,
      ..._trovati.where((d) => !nuovi.contains(d)),
    ];

    return Scaffold(
      appBar: AppBar(title: const Text('DuckDeck · Rete')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: Text(_messaggio),
          ),
          if (_inCorso) LinearProgressIndicator(value: _progresso),
          if (archivio != null && nuovi.isNotEmpty)
            ListTile(
              leading: const Icon(Icons.new_releases, color: Colors.amber),
              title: Text('Dispositivi nuovi: ${nuovi.length}'),
              subtitle: const Text('Tocca quelli che riconosci'),
              trailing: TextButton(
                onPressed: _inCorso
                    ? null
                    : () => _ricordaTutti(nuovi, archivio),
                child: const Text('Li conosco tutti'),
              ),
            ),
          Expanded(
            child: ListView.builder(
              padding: const EdgeInsets.only(bottom: 88),
              itemCount: ordinati.length,
              itemBuilder: (context, i) =>
                  _riga(ordinati[i], nuovo: i < nuovi.length),
            ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _inCorso ? null : _avvia,
        icon: const Icon(Icons.radar),
        label: Text(_inCorso ? 'Attendi' : 'Scansiona'),
      ),
    );
  }

  Widget _riga(Dispositivo d, {required bool nuovo}) {
    final attenzione = d.porteAperte.any(porteDaControllare.contains);
    final archivio = _archivio;
    final etichetta = archivio?.etichetta(d);
    final mio = d.ip == _mioIp;
    final titolo = mio ? 'Questo telefono' : (etichetta ?? d.nome ?? d.ip);
    final servizi = d.porteAperte.isEmpty
        ? 'Nessuna porta aperta tra quelle controllate'
        : d.porteAperte.map((p) => '$p ${porteNote[p]}').join(', ');

    return ListTile(
      leading: Icon(
        attenzione ? Icons.warning_amber : Icons.devices,
        color: attenzione ? Colors.orange : null,
      ),
      title: Text(titolo),
      subtitle: Text('${d.ip}\n$servizi'),
      isThreeLine: true,
      trailing: nuovo
          ? const Text('NUOVO', style: TextStyle(color: Colors.amber))
          : etichetta != null
          ? const Icon(Icons.verified_user, semanticLabel: 'Conosciuto')
          : null,
      onTap: mio || archivio == null ? null : () => _modifica(d, archivio),
    );
  }
}

/// Chiede l'etichetta di un dispositivo. Restituisce il testo da salvare,
/// una stringa vuota per dimenticarlo, null se si annulla.
class FinestraEtichetta extends StatefulWidget {
  const FinestraEtichetta({
    super.key,
    required this.iniziale,
    required this.conosciuto,
  });

  final String iniziale;
  final bool conosciuto;

  @override
  State<FinestraEtichetta> createState() => _FinestraEtichettaState();
}

class _FinestraEtichettaState extends State<FinestraEtichetta> {
  late final _testo = TextEditingController(text: widget.iniziale);

  @override
  void dispose() {
    _testo.dispose();
    super.dispose();
  }

  void _conferma() {
    final etichetta = _testo.text.trim();
    if (etichetta.isNotEmpty) Navigator.pop(context, etichetta);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Dispositivo conosciuto'),
      content: TextField(
        controller: _testo,
        autofocus: true,
        decoration: const InputDecoration(
          labelText: 'Come lo chiami?',
          hintText: 'Es. TV salotto',
        ),
        onSubmitted: (_) => _conferma(),
      ),
      actions: [
        if (widget.conosciuto)
          TextButton(
            onPressed: () => Navigator.pop(context, ''),
            child: const Text('Dimentica'),
          ),
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Annulla'),
        ),
        FilledButton(onPressed: _conferma, child: const Text('Salva')),
      ],
    );
  }
}
