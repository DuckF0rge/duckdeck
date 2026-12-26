import 'dart:async';

import 'package:material_ui/material_ui.dart';

import 'bluetooth.dart';
import 'segnale.dart';

/// Guida verso un dispositivo BLE: l'indicatore sale quando ci si avvicina.
/// La ricerca parte aprendo la pagina e si ferma uscendo.
class PaginaCerca extends StatefulWidget {
  const PaginaCerca({super.key, required this.dispositivo});

  final DispositivoBle dispositivo;

  @override
  State<PaginaCerca> createState() => _PaginaCercaState();
}

class _PaginaCercaState extends State<PaginaCerca> {
  /// Dopo questo silenzio il segnale mostrato non è più attendibile.
  static const _silenzioMassimo = Duration(seconds: 8);

  final _scanner = ScannerBle();
  final _segnale = Segnale();
  final _daUltimoAnnuncio = Stopwatch();

  Timer? _orologio;
  String? _errore;

  @override
  void initState() {
    super.initState();
    _avvia();
  }

  @override
  void dispose() {
    _orologio?.cancel();
    _scanner.ferma().ignore();
    super.dispose();
  }

  Future<void> _avvia() async {
    try {
      if (!await _scanner.acceso()) {
        if (mounted) setState(() => _errore = 'Accendi il Bluetooth e riapri');
        return;
      }
      if (!mounted) return;
      _daUltimoAnnuncio.start();
      await _scanner.avvia(_ricevi);
    } catch (e) {
      if (mounted) setState(() => _errore = 'Errore: $e');
      return;
    }
    if (!mounted) {
      _scanner.ferma().ignore();
      return;
    }
    _orologio = Timer.periodic(
      const Duration(milliseconds: 500),
      (_) => setState(() {}),
    );
  }

  void _ricevi(DispositivoBle annuncio) {
    final dbm = annuncio.segnale;
    if (annuncio.id != widget.dispositivo.id || dbm == null) return;
    _segnale.aggiungi(dbm);
    _daUltimoAnnuncio.reset();
  }

  @override
  Widget build(BuildContext context) {
    final testi = Theme.of(context).textTheme;
    final dbm = _segnale.dbm;
    final perso = _daUltimoAnnuncio.elapsed > _silenzioMassimo;

    return Scaffold(
      appBar: AppBar(title: Text(widget.dispositivo.nome ?? 'Senza nome')),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            children: [
              SizedBox.square(
                dimension: 220,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    CircularProgressIndicator(
                      value: perso ? 0 : _segnale.forza,
                      strokeWidth: 16,
                      backgroundColor: Colors.white12,
                    ),
                    Center(
                      child: Text(
                        dbm == null || perso ? '--' : '$dbm dBm',
                        style: testi.headlineMedium,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 32),
              Text(
                _guida(dbm, perso),
                style: testi.titleLarge,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 16),
              const Text(
                'Muoviti piano e fermati qualche secondo: il segnale arriva '
                'in ritardo e oscilla anche da fermo.',
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _guida(int? dbm, bool perso) {
    final errore = _errore;
    if (errore != null) return errore;
    if (perso) {
      return 'Nessun segnale: è lontano, spento o ha cambiato indirizzo';
    }
    if (dbm == null) return 'In ascolto...';
    if (dbm >= -50) return 'Ci sei quasi!';
    return switch (_segnale.andamento) {
      Andamento.avvicinamento => 'Ti stai avvicinando',
      Andamento.allontanamento => 'Ti stai allontanando',
      Andamento.stabile => 'Segnale stabile: prova un\'altra direzione',
    };
  }
}
