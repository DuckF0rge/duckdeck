import 'package:material_ui/material_ui.dart';

import 'dump.dart';

String _esa(List<int> dati) =>
    dati.map((b) => b.toRadixString(16).padLeft(2, '0')).join(' ');

/// Mostra il contenuto letto da una tessera, settore per settore.
class PaginaDump extends StatelessWidget {
  const PaginaDump({super.key, required this.dump, this.suSalva});

  final Dump dump;

  /// null se il dump è già salvato o non si può salvare.
  final VoidCallback? suSalva;

  @override
  Widget build(BuildContext context) {
    final t = dump.tessera;
    return Scaffold(
      appBar: AppBar(
        title: Text(t.tipo),
        actions: [
          if (suSalva != null)
            IconButton(
              icon: const Icon(Icons.save),
              tooltip: 'Salva',
              onPressed: suSalva,
            ),
        ],
      ),
      body: ListView(
        children: [
          ListTile(
            title: Text('Numero: ${t.uidLeggibile}'),
            subtitle: Text(
              'Settori letti: ${dump.letti} su ${dump.totali}'
              '${dump.completo ? '' : '  (alcuni messaggi non sono arrivati)'}',
            ),
          ),
          const Divider(),
          for (final s in dump.settori) _settore(s),
        ],
      ),
    );
  }

  Widget _settore(SettoreDump s) {
    final sottotitolo = s.esito == EsitoSettore.letto
        ? 'Aperto con ${s.chiave} #${s.keyIndex + 1}'
        : s.esito.descrizione;
    return ExpansionTile(
      leading: Icon(
        s.esito == EsitoSettore.letto ? Icons.lock_open : Icons.lock,
        color: s.esito == EsitoSettore.letto ? null : Colors.orange,
      ),
      title: Text('Settore ${s.settore}'),
      subtitle: Text(sottotitolo),
      children: [
        for (var b = 0; b < 4; b++)
          ListTile(
            dense: true,
            leading: Text('$b'),
            title: Text(
              s.blocchi[b] == null ? 'non letto' : _esa(s.blocchi[b]!),
              style: const TextStyle(fontFamily: 'monospace'),
            ),
          ),
      ],
    );
  }
}
