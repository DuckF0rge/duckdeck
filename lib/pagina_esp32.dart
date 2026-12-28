import 'package:material_ui/material_ui.dart';

import 'bluetooth.dart';
import 'esp32.dart';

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
    suLed: (acceso) {
      if (mounted) setState(() => _led = acceso);
    },
    suCaduta: () => _passa(_Fase.scollegata, 'Collegamento interrotto'),
  );

  _Fase _fase = _Fase.scollegata;
  String _messaggio = 'Accendi la ESP32 e premi Collega';
  bool _led = false;

  @override
  void dispose() {
    _scheda.scollega().ignore();
    super.dispose();
  }

  void _passa(_Fase fase, String messaggio) {
    if (!mounted) return;
    setState(() {
      _fase = fase;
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
        _passa(_Fase.collegata, 'Collegata');
      } else {
        _passa(
          _Fase.scollegata,
          'Scheda non trovata. È accesa? La Posizione del telefono è attiva?',
        );
      }
    } catch (e) {
      _passa(_Fase.scollegata, 'Collegamento non riuscito: $e');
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

  @override
  Widget build(BuildContext context) {
    final collegata = _fase == _Fase.collegata;

    return Scaffold(
      appBar: AppBar(title: const Text('DuckDeck · ESP32')),
      body: ListView(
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
