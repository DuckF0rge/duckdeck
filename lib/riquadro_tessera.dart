import 'package:material_ui/material_ui.dart';

import 'tessera.dart';

/// Il pulsante per leggere una tessera e il risultato dell'ultima lettura.
class RiquadroTessera extends StatelessWidget {
  const RiquadroTessera({
    super.key,
    required this.tessera,
    required this.inLettura,
    required this.suLeggi,
  });

  final Tessera? tessera;
  final bool inLettura;

  /// null quando la scheda non può leggere.
  final VoidCallback? suLeggi;

  @override
  Widget build(BuildContext context) {
    final t = tessera;
    return Column(
      children: [
        ListTile(
          title: const Text('Controllo tessere'),
          subtitle: Text(
            inLettura
                ? 'Avvicina la tessera al lettore...'
                : 'Che tipo di tessera è, e se si copia facilmente',
          ),
          trailing: FilledButton.tonal(
            onPressed: suLeggi,
            child: Text(inLettura ? 'Attendi' : 'Leggi'),
          ),
        ),
        if (t != null)
          ListTile(
            leading: Icon(
              switch (t.robustezza) {
                Robustezza.debole => Icons.warning_amber,
                Robustezza.buona => Icons.verified_user,
                Robustezza.ignota => Icons.help_outline,
              },
              color: t.robustezza == Robustezza.debole ? Colors.orange : null,
            ),
            title: Text('${t.tipo}: ${t.robustezza.descrizione.toLowerCase()}'),
            subtitle: Text(
              '${t.spiegazione}\n'
              'Numero: ${t.uidLeggibile}${t.uidCasuale ? ' (casuale)' : ''}',
            ),
          ),
      ],
    );
  }
}
