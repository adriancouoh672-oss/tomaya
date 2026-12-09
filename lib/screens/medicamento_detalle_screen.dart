import 'package:flutter/material.dart';

import '../models/medicamento.dart';
import '../models/toma.dart';
import '../services/app_state.dart';
import '../services/medicamento_service.dart';
import '../services/toma_service.dart';
import '../theme/app_theme.dart';
import '../utils/errores.dart';
import '../utils/fechas.dart';
import '../utils/validadores.dart';
import '../widgets/estados.dart';
import 'medicamento_form_screen.dart';

/// Detalle de un medicamento: foto, frecuencia, existencias y su
/// cumplimiento de los últimos 14 días.
class MedicamentoDetalleScreen extends StatefulWidget {
  const MedicamentoDetalleScreen({super.key, required this.medicamento});

  final Medicamento medicamento;

  @override
  State<MedicamentoDetalleScreen> createState() =>
      _MedicamentoDetalleScreenState();
}

class _MedicamentoDetalleScreenState extends State<MedicamentoDetalleScreen> {
  late Medicamento _m;
  Future<String?>? _urlFoto;
  late Future<List<Toma>> _tomas;
  bool _ocupado = false;

  static const _dias = 14;

  @override
  void initState() {
    super.initState();
    _m = widget.medicamento;
    _urlFoto = MedicamentoService.instancia.urlFoto(_m.fotoPath);
    _tomas = _cargarTomas();
  }

  Future<List<Toma>> _cargarTomas() {
    final hoy = Fechas.soloFecha(DateTime.now());
    return TomaService.instancia
        .entre(hoy.subtract(const Duration(days: _dias - 1)), hoy)
        .then((l) => l.where((t) => t.medicamentoId == _m.id).toList());
  }

  Future<void> _recargar() async {
    final meds = await MedicamentoService.instancia.listar();
    final actual = meds.where((x) => x.id == _m.id).toList();
    if (actual.isEmpty) {
      // Se eliminó desde el formulario.
      if (mounted) Navigator.of(context).pop();
      return;
    }
    setState(() {
      _m = actual.first;
      _urlFoto = MedicamentoService.instancia.urlFoto(_m.fotoPath);
      _tomas = _cargarTomas();
    });
  }

  Future<void> _editar() async {
    final cambio = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
          builder: (_) => MedicamentoFormScreen(medicamento: _m)),
    );
    if (cambio == true) await _recargar();
  }

  Future<void> _pausarOReanudar() async {
    setState(() => _ocupado = true);
    try {
      final nuevo = Medicamento.fromMap({
        ..._m.toCache(),
        'activo': !_m.activo,
      });
      await MedicamentoService.instancia.actualizar(_m.id, nuevo);
      AppState.avisarCambio();
      AppState.sincronizarEnSegundoPlano();
      await _recargar();
      if (mounted) {
        mostrarMensaje(context,
            _m.activo ? 'Recordatorios reanudados.' : 'Recordatorios pausados.');
      }
    } catch (e) {
      if (mounted) mostrarMensaje(context, mensajeDeError(e), error: true);
    } finally {
      if (mounted) setState(() => _ocupado = false);
    }
  }

  Future<void> _compreMas() async {
    final ctrl = TextEditingController();
    final cantidad = await showDialog<double>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Ya compré más'),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: InputDecoration(
            labelText: '¿Cuánto compraste?',
            suffixText: _m.unidad,
            hintText: _m.tipo == TipoMedicamento.jarabe ? 'Ej. 120' : 'Ej. 30',
          ),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancelar')),
          FilledButton(
            style: FilledButton.styleFrom(minimumSize: const Size(110, 48)),
            onPressed: () {
              final n = Validadores.leerDecimal(ctrl.text);
              if (n != null && n > 0 && n <= 99999) Navigator.pop(ctx, n);
            },
            child: const Text('Sumar'),
          ),
        ],
      ),
    );
    // Se libera después de la animación de cierre del diálogo: liberarlo
    // de inmediato rompía la pantalla (el campo aún estaba visible).
    Future.delayed(const Duration(seconds: 1), ctrl.dispose);
    if (cantidad == null) return;
    setState(() => _ocupado = true);
    try {
      await MedicamentoService.instancia.ajustarExistencias(_m, cantidad);
      AppState.avisarCambio();
      await _recargar();
      if (mounted) {
        mostrarMensaje(context,
            'Listo: ahora tienes ${Medicamento.numero(_m.existencias ?? 0)} ${_m.unidad}.');
      }
    } catch (e) {
      if (mounted) mostrarMensaje(context, mensajeDeError(e), error: true);
    } finally {
      if (mounted) setState(() => _ocupado = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Detalle'),
        actions: [
          IconButton(
            tooltip: 'Editar',
            onPressed: _ocupado ? null : _editar,
            icon: const Icon(Icons.edit_outlined),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _recargar,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 32),
          children: [
            _Foto(url: _urlFoto, icono: _m.tipo.icono),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(child: Text(_m.nombre, style: t.headlineSmall)),
                if (!_m.activo)
                  const Chip(
                    label: Text('Pausado'),
                    avatar: Icon(Icons.pause_circle_outline, size: 18),
                  ),
              ],
            ),
            Text('${_m.tipo.etiqueta} · ${_m.resumen}', style: t.bodyLarge),
            const SizedBox(height: 12),
            Tarjeta(
              child: Column(
                children: [
                  _Fila(
                      icono: Icons.repeat,
                      titulo: 'Frecuencia',
                      valor: _m.frecuenciaTexto),
                  if (!_m.esSegunNecesidad)
                    _Fila(
                        icono: Icons.schedule,
                        titulo: 'Horas',
                        valor: _m.horas.join(', ')),
                  _Fila(
                    icono: Icons.event,
                    titulo: 'Tratamiento',
                    valor: _m.fechaFin == null
                        ? 'Desde ${Fechas.corta(_m.fechaInicio)}'
                        : '${Fechas.corta(_m.fechaInicio)} – ${Fechas.corta(_m.fechaFin!)}',
                  ),
                  if (_m.notas != null)
                    _Fila(
                        icono: Icons.notes, titulo: 'Notas', valor: _m.notas!),
                ],
              ),
            ),
            if (_m.controlaExistencias)
              Tarjeta(
                borde: _m.existenciasBajas ? AppColors.acento : null,
                child: Row(
                  children: [
                    Icon(Icons.inventory_2_outlined,
                        color: _m.existenciasBajas
                            ? AppColors.acento
                            : AppColors.primario),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                              'Quedan ${Medicamento.numero(_m.existencias!)} ${_m.unidad}',
                              style: t.titleMedium),
                          Text(
                            _m.esSegunNecesidad
                                ? 'Se descuenta en cada toma'
                                : 'Alcanza para ${_m.diasRestantes} día(s)',
                            style: TextStyle(
                                color: _m.existenciasBajas
                                    ? AppColors.acento
                                    : Colors.black54),
                          ),
                        ],
                      ),
                    ),
                    FilledButton(
                      style: FilledButton.styleFrom(
                          minimumSize: const Size(110, 48),
                          backgroundColor: AppColors.acento),
                      onPressed: _ocupado ? null : _compreMas,
                      child: const Text('Compré más'),
                    ),
                  ],
                ),
              ),
            const SizedBox(height: 8),
            Text('Últimos $_dias días', style: t.titleMedium),
            FutureBuilder<List<Toma>>(
              future: _tomas,
              builder: (context, snap) {
                if (snap.connectionState != ConnectionState.done) {
                  return const Padding(
                    padding: EdgeInsets.all(24),
                    child: Center(child: CircularProgressIndicator()),
                  );
                }
                if (snap.hasError) {
                  return Padding(
                    padding: const EdgeInsets.all(12),
                    child: Text(mensajeDeError(snap.error!)),
                  );
                }
                return _Cumplimiento(m: _m, tomas: snap.data!, dias: _dias);
              },
            ),
            const SizedBox(height: 16),
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                  minimumSize: const Size.fromHeight(52)),
              onPressed: _ocupado ? null : _pausarOReanudar,
              icon: Icon(_m.activo ? Icons.pause : Icons.play_arrow),
              label: Text(
                  _m.activo ? 'Pausar recordatorios' : 'Reanudar recordatorios',
                  style: const TextStyle(fontSize: 17)),
            ),
          ],
        ),
      ),
    );
  }
}

class _Foto extends StatelessWidget {
  const _Foto({required this.url, required this.icono});
  final Future<String?>? url;
  final IconData icono;

  @override
  Widget build(BuildContext context) {
    final vacio = Container(
      color: AppColors.primario.withValues(alpha: 0.08),
      child: Center(child: Icon(icono, size: 72, color: AppColors.primario)),
    );
    return ClipRRect(
      borderRadius: BorderRadius.circular(20),
      child: SizedBox(
        height: 200,
        width: double.infinity,
        child: url == null
            ? vacio
            : FutureBuilder<String?>(
                future: url,
                builder: (context, snap) {
                  if (snap.connectionState != ConnectionState.done) {
                    return const Center(child: CircularProgressIndicator());
                  }
                  if (snap.data == null) return vacio;
                  return Image.network(snap.data!,
                      fit: BoxFit.cover, errorBuilder: (_, __, ___) => vacio);
                },
              ),
      ),
    );
  }
}

class _Fila extends StatelessWidget {
  const _Fila({required this.icono, required this.titulo, required this.valor});
  final IconData icono;
  final String titulo;
  final String valor;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icono, size: 22, color: AppColors.primario),
          const SizedBox(width: 12),
          SizedBox(
              width: 104,
              child: Text(titulo,
                  style: const TextStyle(
                      fontSize: 15, color: Colors.black54))),
          Expanded(child: Text(valor, style: const TextStyle(fontSize: 16))),
        ],
      ),
    );
  }
}

/// Cuadrícula de los últimos días: verde = completo, ámbar = parcial,
/// rojo = ninguna, gris = no tocaba.
class _Cumplimiento extends StatelessWidget {
  const _Cumplimiento(
      {required this.m, required this.tomas, required this.dias});
  final Medicamento m;
  final List<Toma> tomas;
  final int dias;

  @override
  Widget build(BuildContext context) {
    final hoy = Fechas.soloFecha(DateTime.now());
    final ahora = DateTime.now();
    if (m.esSegunNecesidad) {
      return Tarjeta(
        child: Text(
          tomas.isEmpty
              ? 'Sin tomas registradas.'
              : '${tomas.length} toma(s) en $dias días · '
                  'promedio ${(tomas.length / dias).toStringAsFixed(1)} por día',
          style: const TextStyle(fontSize: 16),
        ),
      );
    }
    var esperadas = 0, hechas = 0;
    final celdas = <Widget>[];
    for (var i = dias - 1; i >= 0; i--) {
      final dia = hoy.subtract(Duration(days: i));
      var e = 0, h = 0;
      if (m.aplicaEn(dia)) {
        for (final hora in m.horas) {
          final tomada = tomas.any((t) =>
              t.horaProgramada == hora && Fechas.soloFecha(t.fecha) == dia);
          final vencida = ahora.isAfter(Fechas.enHora(dia, hora)
              .add(const Duration(minutes: TomaService.toleranciaMinutos)));
          if (!tomada && !vencida) continue;
          e++;
          if (tomada) h++;
        }
      }
      esperadas += e;
      hechas += h;
      final color = e == 0
          ? Colors.grey.shade300
          : h == e
              ? AppColors.tomada
              : h == 0
                  ? AppColors.omitida
                  : AppColors.pendiente;
      celdas.add(Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 30,
            height: 30,
            decoration: BoxDecoration(
                color: color, borderRadius: BorderRadius.circular(8)),
            alignment: Alignment.center,
            child: e == 0
                ? null
                : Text('$h/$e',
                    style: const TextStyle(
                        fontSize: 10,
                        color: Colors.white,
                        fontWeight: FontWeight.w700)),
          ),
          const SizedBox(height: 2),
          Text('${dia.day}',
              style: const TextStyle(fontSize: 11, color: Colors.black54)),
        ],
      ));
    }
    final p = esperadas == 0 ? 0 : (hechas * 100 / esperadas).round();
    return Tarjeta(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            esperadas == 0
                ? 'Aún no hay tomas en este periodo.'
                : '$p % de cumplimiento · $hechas de $esperadas tomas',
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 10),
          Wrap(spacing: 6, runSpacing: 8, children: celdas),
          const SizedBox(height: 8),
          const Text('Verde: completo · Ámbar: parcial · Rojo: omitido',
              style: TextStyle(fontSize: 12, color: Colors.black54)),
        ],
      ),
    );
  }
}
