import 'package:material_ui/material_ui.dart';

import 'finestra_frase.dart';
import 'frasi.dart';

/// I testi salvati. Toccandone uno la scheda lo scrive sul PC.
class ElencoFrasi extends StatefulWidget {
  const ElencoFrasi({super.key, required this.suScrivi});

  /// null quando la scheda non può scrivere.
  final void Function(Frase)? suScrivi;

  @override
  State<ElencoFrasi> createState() => _ElencoFrasiState();
}

class _ElencoFrasiState extends State<ElencoFrasi> {
  /// null finché non sono state lette, per non sovrascriverle con un vuoto.
  List<Frase>? _frasi;
  String? _errore;

  @override
  void initState() {
    super.initState();
    _carica();
  }

  Future<void> _carica() async {
    try {
      final frasi = await caricaFrasi();
      if (mounted) setState(() => _frasi = frasi);
    } catch (e) {
      if (mounted) setState(() => _errore = 'Testi non leggibili: $e');
    }
  }

  Future<void> _cambia(List<Frase> nuove) async {
    setState(() => _frasi = nuove);
    try {
      await salvaFrasi(nuove);
    } catch (e) {
      if (mounted) setState(() => _errore = 'Salvataggio non riuscito: $e');
    }
  }

  Future<Frase?> _chiedi([Frase? iniziale]) => showDialog<Frase>(
    context: context,
    builder: (_) => FinestraFrase(iniziale: iniziale),
  );

  Future<void> _aggiungi(List<Frase> frasi) async {
    final nuova = await _chiedi();
    if (nuova != null && mounted) await _cambia([...frasi, nuova]);
  }

  Future<void> _modifica(List<Frase> frasi, int i) async {
    final nuova = await _chiedi(frasi[i]);
    if (nuova != null && mounted) await _cambia([...frasi]..[i] = nuova);
  }

  @override
  Widget build(BuildContext context) {
    final frasi = _frasi;
    final errore = _errore;
    final scrivi = widget.suScrivi;

    return Column(
      children: [
        ListTile(
          title: const Text('Tastiera'),
          subtitle: Text(
            errore ?? 'Apri la finestra giusta sul PC, poi tocca un testo',
          ),
          trailing: IconButton(
            icon: const Icon(Icons.add),
            tooltip: 'Nuovo testo',
            onPressed: frasi == null ? null : () => _aggiungi(frasi),
          ),
        ),
        if (frasi != null)
          for (var i = 0; i < frasi.length; i++) _riga(frasi, i, scrivi),
      ],
    );
  }

  Widget _riga(List<Frase> frasi, int i, void Function(Frase)? scrivi) {
    final frase = frasi[i];
    return ListTile(
      leading: const Icon(Icons.keyboard),
      title: Text(frase.nome),
      subtitle: Text(
        frase.invio ? '${frase.testo}  ⏎' : frase.testo,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      onTap: scrivi == null ? null : () => scrivi(frase),
      trailing: PopupMenuButton<void Function()>(
        onSelected: (azione) => azione(),
        itemBuilder: (_) => [
          PopupMenuItem(
            value: () => _modifica(frasi, i),
            child: const Text('Modifica'),
          ),
          PopupMenuItem(
            value: () => _cambia([...frasi]..removeAt(i)),
            child: const Text('Elimina'),
          ),
        ],
      ),
    );
  }
}
