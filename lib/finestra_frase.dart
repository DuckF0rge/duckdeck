import 'package:material_ui/material_ui.dart';

import 'frasi.dart';
import 'protocollo.dart';

/// Crea o modifica una frase. Restituisce null se si annulla.
class FinestraFrase extends StatefulWidget {
  const FinestraFrase({super.key, this.iniziale});

  final Frase? iniziale;

  @override
  State<FinestraFrase> createState() => _FinestraFraseState();
}

class _FinestraFraseState extends State<FinestraFrase> {
  late final _nome = TextEditingController(text: widget.iniziale?.nome);
  late final _testo = TextEditingController(text: widget.iniziale?.testo);
  late bool _invio = widget.iniziale?.invio ?? false;
  String? _errore;

  @override
  void dispose() {
    _nome.dispose();
    _testo.dispose();
    super.dispose();
  }

  void _salva() {
    final frase = Frase(
      nome: _nome.text.trim(),
      testo: _testo.text,
      invio: _invio,
    );
    final errore = frase.nome.isEmpty
        ? 'Manca il nome'
        : Protocollo.erroreTesto(frase.daScrivere);
    if (errore != null) {
      setState(() => _errore = errore);
      return;
    }
    Navigator.pop(context, frase);
  }

  @override
  Widget build(BuildContext context) {
    final errore = _errore;
    return AlertDialog(
      title: Text(widget.iniziale == null ? 'Nuovo testo' : 'Modifica testo'),
      scrollable: true,
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            controller: _nome,
            decoration: const InputDecoration(labelText: 'Nome'),
          ),
          TextField(
            controller: _testo,
            minLines: 2,
            maxLines: 5,
            autocorrect: false,
            enableSuggestions: false,
            decoration: const InputDecoration(
              labelText: 'Testo da scrivere',
              helperText: 'Non salvare password: qui non sono protette',
            ),
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Premi Invio alla fine'),
            value: _invio,
            onChanged: (v) => setState(() => _invio = v),
          ),
          if (errore != null)
            Text(errore, style: const TextStyle(color: Colors.orange)),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Annulla'),
        ),
        FilledButton(onPressed: _salva, child: const Text('Salva')),
      ],
    );
  }
}
