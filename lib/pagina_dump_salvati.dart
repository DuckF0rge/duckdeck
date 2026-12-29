import 'package:material_ui/material_ui.dart';

import 'dump.dart';
import 'pagina_dump.dart';

/// L'elenco delle tessere lette e salvate.
class PaginaDumpSalvati extends StatefulWidget {
  const PaginaDumpSalvati({super.key});

  @override
  State<PaginaDumpSalvati> createState() => _PaginaDumpSalvatiState();
}

class _PaginaDumpSalvatiState extends State<PaginaDumpSalvati> {
  List<Dump>? _dumps;

  @override
  void initState() {
    super.initState();
    _carica();
  }

  Future<void> _carica() async {
    final dumps = await caricaDump();
    if (mounted) setState(() => _dumps = dumps);
  }

  Future<void> _elimina(int i) async {
    final dumps = [..._dumps!]..removeAt(i);
    setState(() => _dumps = dumps);
    await scriviDump(dumps);
  }

  @override
  Widget build(BuildContext context) {
    final dumps = _dumps;
    return Scaffold(
      appBar: AppBar(title: const Text('Tessere salvate')),
      body: dumps == null
          ? const Center(child: CircularProgressIndicator())
          : dumps.isEmpty
          ? const Center(child: Text('Nessuna tessera salvata'))
          : ListView.builder(
              itemCount: dumps.length,
              itemBuilder: (context, i) {
                final d = dumps[i];
                return ListTile(
                  leading: const Icon(Icons.badge),
                  title: Text(d.tessera.tipo),
                  subtitle: Text(
                    '${d.tessera.uidLeggibile}\n'
                    'Settori letti: ${d.letti} su ${d.totali}',
                  ),
                  isThreeLine: true,
                  trailing: IconButton(
                    icon: const Icon(Icons.delete_outline),
                    onPressed: () => _elimina(i),
                  ),
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute<void>(
                      builder: (_) => PaginaDump(dump: d),
                    ),
                  ),
                );
              },
            ),
    );
  }
}
