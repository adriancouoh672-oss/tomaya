import 'package:flutter/material.dart';

import '../models/medicamento.dart';
import '../models/toma.dart';
import '../services/app_state.dart';
import '../services/medicamento_service.dart';
import '../services/reporte_service.dart';
import '../services/toma_service.dart';
import '../theme/app_theme.dart';
import '../utils/errores.dart';
import '../utils/fechas.dart';
import '../widgets/estados.dart';

/// Historial de cumplimiento para mostrar al médico.
class HistorialScreen extends StatefulWidget {
  const HistorialScreen({super.key});

  @override
  State<HistorialScreen> createState() => _HistorialScreenState();
}

class _HistorialScreenState extends State<HistorialScreen> {
  int _dias = 7;
  late Future<_Reporte> _reporte;
  bool _generando = false;

  Future<void> _compartirPdf() async {
    setState(() => _generando = true);
    try {
      await ReporteService.compartir(dias: _dias);
    } catch (e) {
      if (mounted) mostrarMensaje(context, mensajeDeError(e), error: true);
    } finally {
      if (mounted) setState(() => _generando = false);
    }
  }

  @override
  void initState() {
    super.initState();
    _reporte = _cargar();
    AppState.cambios.addListener(_recargar);
  }

  @override
  void dispose() {
    AppState.cambios.removeListener(_recargar);
    super.dispose();
  }

  void _recargar() {
    if (mounted) setState(() {
      _reporte = _cargar();
    });
  }

  Future<_Reporte> _cargar() async {
    final hoy = Fechas.soloFecha(DateTime.now());
    final desde = hoy.subtract(Duration(days: _dias - 1));
    final meds = await MedicamentoService.instancia.listar();
    final tomas = await TomaService.instancia.entre(desde, hoy);
    return _Reporte.calcular(meds, tomas, desde, hoy, DateTime.now());
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Historial')),
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'fab_reporte', // etiqueta única: dos botones flotantes conviven
        onPressed: _generando ? null : _compartirPdf,
        backgroundColor: AppColors.acento,
        foregroundColor: Colors.white,
        icon: _generando
            ? const SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(
                    strokeWidth: 2.5, color: Colors.white))
            : const Icon(Icons.picture_as_pdf),
        label: Text('Reporte para el médico ($_dias días)',
            style: const TextStyle(fontSize: 16)),
      ),
      body: FutureBuilder<_Reporte>(
        future: _reporte,
        builder: (context, snap) {
          if (snap.connectionState == ConnectionState.waiting &&
              !snap.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snap.hasError) {
            return VistaError(
                mensaje: mensajeDeError(snap.error!), reintentar: _recargar);
          }
          final r = snap.data!;
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 96),
            children: [
              SegmentedButton<int>(
                segments: const [
                  ButtonSegment(value: 7, label: Text('7 días')),
                  ButtonSegment(value: 30, label: Text('30 días')),
                ],
                selected: {_dias},
                onSelectionChanged: (s) {
                  _dias = s.first;
                  _recargar();
                },
              ),
              const SizedBox(height: 16),
              if (r.esperadas == 0)
                const SizedBox(
                  height: 300,
                  child: EstadoVacio(
                    icono: Icons.insights_outlined,
                    titulo: 'Sin historial todavía',
                    mensaje: 'Cuando registres tus tomas verás aquí '
                        'tu cumplimiento.',
                  ),
                )
              else ...[
                _Porcentaje(
                  titulo: 'Cumplimiento general',
                  tomadas: r.tomadas,
                  esperadas: r.esperadas,
                  grande: true,
                ),
                const SizedBox(height: 16),
                Text('Por día', style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: 8),
                _BarrasPorDia(dias: r.porDia),
                const SizedBox(height: 20),
                Text('Por medicamento',
                    style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: 4),
                for (final e in r.porMedicamento)
                  _Porcentaje(
                    titulo: e.medicamento.nombre,
                    tomadas: e.tomadas,
                    esperadas: e.esperadas,
                  ),
              ],
            ],
          );
        },
      ),
    );
  }
}

class _ResumenMed {
  _ResumenMed(this.medicamento, this.tomadas, this.esperadas);
  final Medicamento medicamento;
  final int tomadas;
  final int esperadas;
}

class _ResumenDia {
  _ResumenDia(this.dia, this.tomadas, this.esperadas);
  final DateTime dia;
  final int tomadas;
  final int esperadas;
}

class _Reporte {
  _Reporte(this.porMedicamento, this.porDia);

  final List<_ResumenMed> porMedicamento;
  final List<_ResumenDia> porDia;

  int get tomadas => porMedicamento.fold(0, (s, e) => s + e.tomadas);
  int get esperadas => porMedicamento.fold(0, (s, e) => s + e.esperadas);

  /// Cuenta las tomas esperadas (horas ya vencidas) y las confirmadas.
  static _Reporte calcular(List<Medicamento> meds, List<Toma> tomas,
      DateTime desde, DateTime hasta, DateTime ahora) {
    final porMed = <_ResumenMed>[];
    final esperadasDia = <DateTime, int>{};
    final tomadasDia = <DateTime, int>{};

    for (final m in meds) {
      var esperadas = 0;
      var tomadas = 0;
      for (var d = desde; !d.isAfter(hasta); d = d.add(const Duration(days: 1))) {
        final dia = Fechas.soloFecha(d);
        if (!m.aplicaEn(dia)) continue;
        for (final h in m.horas) {
          final tomada = tomas.any((t) =>
              t.medicamentoId == m.id &&
              t.horaProgramada == h &&
              Fechas.soloFecha(t.fecha) == dia);
          final vencida = ahora.isAfter(Fechas.enHora(dia, h)
              .add(const Duration(minutes: TomaService.toleranciaMinutos)));
          if (!tomada && !vencida) continue; // aún no toca
          esperadas++;
          esperadasDia[dia] = (esperadasDia[dia] ?? 0) + 1;
          if (tomada) {
            tomadas++;
            tomadasDia[dia] = (tomadasDia[dia] ?? 0) + 1;
          }
        }
      }
      if (esperadas > 0) porMed.add(_ResumenMed(m, tomadas, esperadas));
    }

    final porDia = <_ResumenDia>[];
    for (var d = desde; !d.isAfter(hasta); d = d.add(const Duration(days: 1))) {
      final dia = Fechas.soloFecha(d);
      porDia.add(_ResumenDia(dia, tomadasDia[dia] ?? 0, esperadasDia[dia] ?? 0));
    }
    porMed.sort((a, b) => a.medicamento.nombre.compareTo(b.medicamento.nombre));
    return _Reporte(porMed, porDia);
  }
}

class _Porcentaje extends StatelessWidget {
  const _Porcentaje({
    required this.titulo,
    required this.tomadas,
    required this.esperadas,
    this.grande = false,
  });

  final String titulo;
  final int tomadas;
  final int esperadas;
  final bool grande;

  @override
  Widget build(BuildContext context) {
    final p = esperadas == 0 ? 0.0 : tomadas / esperadas;
    final color = p >= 0.9
        ? AppColors.tomada
        : p >= 0.7
            ? AppColors.pendiente
            : AppColors.omitida;
    return Tarjeta(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(titulo,
                    style: grande
                        ? Theme.of(context).textTheme.titleLarge
                        : Theme.of(context).textTheme.titleMedium),
              ),
              Text('${(p * 100).round()} %',
                  style: TextStyle(
                      fontSize: grande ? 30 : 20,
                      fontWeight: FontWeight.w700,
                      color: color)),
            ],
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: LinearProgressIndicator(
              value: p,
              minHeight: grande ? 12 : 8,
              color: color,
              backgroundColor: Colors.grey.shade200,
            ),
          ),
          const SizedBox(height: 6),
          Text('$tomadas de $esperadas tomas',
              style: const TextStyle(color: Colors.black54, fontSize: 15)),
        ],
      ),
    );
  }
}

class _BarrasPorDia extends StatelessWidget {
  const _BarrasPorDia({required this.dias});
  final List<_ResumenDia> dias;

  @override
  Widget build(BuildContext context) {
    // Con 30 días se muestran solo los últimos 14 para que quepan.
    final visibles = dias.length > 14 ? dias.sublist(dias.length - 14) : dias;
    return Tarjeta(
      child: SizedBox(
        height: 140,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            for (final d in visibles)
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 2),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      Container(
                        height: d.esperadas == 0
                            ? 4
                            : 4 + 96 * (d.tomadas / d.esperadas),
                        decoration: BoxDecoration(
                          color: d.esperadas == 0
                              ? Colors.grey.shade300
                              : d.tomadas == d.esperadas
                                  ? AppColors.tomada
                                  : AppColors.pendiente,
                          borderRadius: BorderRadius.circular(6),
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text('${d.dia.day}',
                          style: const TextStyle(
                              fontSize: 12, color: Colors.black54)),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
