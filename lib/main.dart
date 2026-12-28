import 'package:material_ui/material_ui.dart';

import 'pagina_ble.dart';
import 'pagina_esp32.dart';
import 'pagina_rete.dart';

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
      home: const Schede(),
    );
  }
}

/// La barra in basso che passa da una funzione all'altra.
class Schede extends StatefulWidget {
  const Schede({super.key});

  @override
  State<Schede> createState() => _SchedeState();
}

class _SchedeState extends State<Schede> {
  int _scheda = 0;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      // IndexedStack tiene vive le schede: cambiando non si perdono i risultati.
      body: IndexedStack(
        index: _scheda,
        children: const [PaginaRete(), PaginaBle(), PaginaEsp32()],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _scheda,
        onDestinationSelected: (i) => setState(() => _scheda = i),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.wifi), label: 'Rete'),
          NavigationDestination(icon: Icon(Icons.bluetooth), label: 'Bluetooth'),
          NavigationDestination(icon: Icon(Icons.memory), label: 'ESP32'),
        ],
      ),
    );
  }
}
