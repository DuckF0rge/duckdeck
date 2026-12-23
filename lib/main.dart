import 'package:material_ui/material_ui.dart';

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
  double _progresso = 0;
  bool _inCorso = false;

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
    return Scaffold(
      appBar: AppBar(title: const Text('DuckDeck · Rete')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: Text(_messaggio),
          ),
          if (_inCorso) LinearProgressIndicator(value: _progresso),
          Expanded(
            child: ListView.builder(
              padding: const EdgeInsets.only(bottom: 88),
              itemCount: _trovati.length,
              itemBuilder: (context, i) => _riga(_trovati[i]),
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

  Widget _riga(Dispositivo d) {
    final attenzione = d.porteAperte.any(porteDaControllare.contains);
    final titolo = d.ip == _mioIp ? 'Questo telefono' : (d.nome ?? d.ip);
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
    );
  }
}