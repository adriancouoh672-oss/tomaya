import 'package:flutter/material.dart';

import '../models/medicamento.dart';
import '../models/toma.dart';
import '../services/app_state.dart';
import '../services/auth_service.dart';
import '../services/medicamento_service.dart';
import '../services/notification_service.dart';
import '../services/sin_conexion.dart';
import '../services/toma_service.dart';
import '../theme/app_theme.dart';
import '../utils/errores.dart';
import '../utils/fechas.dart';
import '../widgets/estados.dart';

/// Agenda del día: tomas pendientes, tomadas y omitidas.
class HoyScreen extends StatefulWidget {
  const HoyScreen({super.key});

  @override
  State<HoyScreen> createState() => _HoyScreenState();
}

class _HoyScreenState extends State<HoyScreen> {
  late Future<_DatosHoy> _datos;
  final Set<String> _guardando = {};

  @override
  void initState() {
    super.initState();
    _datos = _cargar();
    AppState.cambios.addListener(_recargar);
  }

  @override
  void dispose() {
    AppState.cambios.removeListener(_recargar);
    super.dispose();
  }

  void _recargar() {
    if (mounted) setState(() {
      _datos = _cargar();
    });
  }

  Future<_DatosHoy> _cargar() async {
    final hoy = DateTime.now();
    final meds = await MedicamentoService.instancia.listar(soloActivos: true);
    final tomas = await TomaService.instancia.entre(hoy, hoy);
    final necesidad = meds.where((m) => m.esSegunNecesidad).toList();
    return _DatosHoy(
      agenda: TomaService.instancia.agenda(hoy, meds, tomas),
      bajas: meds.where((m) => m.existenciasBajas).toList(),
      necesidad: necesidad,
      tomasNecesidad: {
        for (final m in necesidad)
          m.id: tomas.where((t) => t.medicamentoId == m.id).toList(),
      },
    );
  }

  Future<void> _tomar(TomaDelDia t) async {
    final clave = '${t.medicamento.id}|${t.hora}';
    setState(() => _guardando.add(clave));
    try {
      final msg = await AppState.confirmarToma(t.medicamento, t.hora);
      if (mounted) mostrarMensaje(context, msg);
    } catch (e) {
      if (mounted) mostrarMensaje(context, mensajeDeError(e), error: true);
    } finally {
      if (mounted) setState(() => _guardando.remove(clave));
    }
  }

  /// Toma de un medicamento "según necesidad": se registra con la hora
  /// actual.
  Future<void> _tomarAhora(Medicamento m) async {
    final hora = Fechas.hora(DateTime.now());
    final clave = '${m.id}|ahora';
    setState(() => _guardando.add(clave));
    try {
      final msg = await AppState.confirmarToma(m, hora);
      if (mounted) mostrarMensaje(context, msg);
    } catch (e) {
      if (mounted) mostrarMensaje(context, mensajeDeError(e), error: true);
    } finally {
      if (mounted) setState(() => _guardando.remove(clave));
    }
  }

  Future<void> _deshacer(TomaDelDia t) async {
    if (t.toma == null) return;
    try {
      await TomaService.instancia.deshacer(t.toma!);
      if (!t.toma!.esPendiente) {
        await MedicamentoService.instancia
            .ajustarExistencias(t.medicamento, t.medicamento.cantidadPorToma);
      }
      AppState.avisarCambio();
      if (mounted) mostrarMensaje(context, 'Toma desmarcada.');
    } catch (e) {
      if (mounted) mostrarMensaje(context, mensajeDeError(e), error: true);
    }
  }

  Future<void> _salir() async {
    await NotificationService.instancia.cancelarTodo();
    await AuthService.instancia.cerrarSesion();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Hoy'),
        actions: [
          PopupMenuButton<String>(
            onSelected: (v) {
              if (v == 'salir') _salir();
            },
            itemBuilder: (_) => [
              PopupMenuItem(
                enabled: false,
                child: Text(AuthService.instancia.usuario?.email ?? ''),
              ),
              const PopupMenuItem(value: 'salir', child: Text('Cerrar sesión')),
            ],
          ),
        ],
      ),
      body: FutureBuilder<_DatosHoy>(
        future: _datos,
        builder: (context, snap) {
          if (snap.connectionState == ConnectionState.waiting &&
              !snap.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snap.hasError) {
            return VistaError(
              mensaje: mensajeDeError(snap.error!),
              reintentar: _recargar,
            );
          }
          final datos = snap.data!;
          return RefreshIndicator(
            onRefresh: () async {
              _recargar();
              await _datos;
            },
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
              children: [
                Text(
                  _capitalizar(Fechas.larga(DateTime.now())),
                  style: Theme.of(context).textTheme.bodyLarge,
                ),
                const SizedBox(height: 12),
                ValueListenableBuilder<bool>(
                  valueListenable: SinConexion.instancia.sinRed,
                  builder: (_, sinRed, __) => sinRed
                      ? Container(
                          margin: const EdgeInsets.only(bottom: 12),
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: const Color(0xFFEEF2FF),
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: const Row(
                            children: [
                              Icon(Icons.cloud_off, color: Color(0xFF3730A3)),
                              SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  'Sin conexión. Puedes seguir registrando '
                                  'tomas: se enviarán cuando vuelva internet.',
                                  style: TextStyle(fontSize: 15),
                                ),
                              ),
                            ],
                          ),
                        )
                      : const SizedBox.shrink(),
                ),
                _Resumen(agenda: datos.agenda),
                for (final m in datos.bajas) _AvisoExistencias(m: m),
                const SizedBox(height: 8),
                if (datos.agenda.isEmpty && datos.necesidad.isNotEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 12),
                    child: Text('Hoy no hay tomas programadas.',
                        style: TextStyle(fontSize: 16)),
                  )
                else if (datos.agenda.isEmpty)
                  const SizedBox(
                    height: 320,
                    child: EstadoVacio(
                      icono: Icons.event_available,
                      titulo: 'Nada que tomar hoy',
                      mensaje: 'Agrega un medicamento en la pestaña '
                          '"Medicamentos" para ver aquí tus tomas.',
                    ),
                  )
                else
                  for (final t in datos.agenda)
                    _TarjetaToma(
                      t: t,
                      guardando:
                          _guardando.contains('${t.medicamento.id}|${t.hora}'),
                      onTomar: () => _tomar(t),
                      onDeshacer: () => _deshacer(t),
                    ),
                if (datos.necesidad.isNotEmpty) ...[
                  const SizedBox(height: 16),
                  Text('Según necesidad',
                      style: Theme.of(context).textTheme.titleMedium),
                  const SizedBox(height: 4),
                  for (final m in datos.necesidad)
                    _TarjetaNecesidad(
                      m: m,
                      tomasHoy: datos.tomasNecesidad[m.id] ?? const [],
                      guardando: _guardando.contains('${m.id}|ahora'),
                      onTomar: () => _tomarAhora(m),
                    ),
                ],
              ],
            ),
          );
        },
      ),
    );
  }

  static String _capitalizar(String s) =>
      s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);
}

class _DatosHoy {
  _DatosHoy({
    required this.agenda,
    required this.bajas,
    required this.necesidad,
    required this.tomasNecesidad,
  });
  final List<TomaDelDia> agenda;
  final List<Medicamento> bajas;
  final List<Medicamento> necesidad;
  final Map<String, List<Toma>> tomasNecesidad;
}

class _Resumen extends StatelessWidget {
  const _Resumen({required this.agenda});
  final List<TomaDelDia> agenda;

  @override
  Widget build(BuildContext context) {
    final tomadas = agenda.where((t) => t.estado == EstadoToma.tomada).length;
    final total = agenda.length;
    final progreso = total == 0 ? 0.0 : tomadas / total;
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppColors.primario,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        children: [
          SizedBox(
            width: 64,
            height: 64,
            child: CircularProgressIndicator(
              value: progreso,
              strokeWidth: 7,
              backgroundColor: Colors.white24,
              color: Colors.white,
            ),
          ),
          const SizedBox(width: 20),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('$tomadas de $total tomas',
                    style: const TextStyle(
                        color: Colors.white,
                        fontSize: 22,
                        fontWeight: FontWeight.w700)),
                const SizedBox(height: 4),
                Text(
                  total == 0
                      ? 'Sin tomas programadas'
                      : tomadas == total
                          ? '¡Completaste el día!'
                          : 'Vas bien, sigue así',
                  style: const TextStyle(color: Colors.white70, fontSize: 16),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _AvisoExistencias extends StatelessWidget {
  const _AvisoExistencias({required this.m});
  final Medicamento m;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: const Color(0xFFFFF7ED),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AppColors.acento),
        ),
        child: Row(
          children: [
            const Icon(Icons.inventory_2_outlined, color: AppColors.acento),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                '${m.nombre}: quedan '
                '${Medicamento.numero(m.existencias ?? 0)} ${m.unidad} '
                '(${m.diasRestantes} día(s)). Compra más pronto.',
                style: const TextStyle(fontSize: 16),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TarjetaToma extends StatelessWidget {
  const _TarjetaToma({
    required this.t,
    required this.guardando,
    required this.onTomar,
    required this.onDeshacer,
  });

  final TomaDelDia t;
  final bool guardando;
  final VoidCallback onTomar;
  final VoidCallback onDeshacer;

  @override
  Widget build(BuildContext context) {
    final (color, etiqueta, icono) = switch (t.estado) {
      EstadoToma.tomada => (AppColors.tomada, 'Tomada', Icons.check_circle),
      EstadoToma.pendiente => (AppColors.pendiente, 'Pendiente', Icons.schedule),
      EstadoToma.omitida => (AppColors.omitida, 'Omitida', Icons.error_outline),
    };
    final m = t.medicamento;
    return Tarjeta(
      borde: t.estado == EstadoToma.pendiente ? AppColors.pendiente : null,
      child: Row(
        children: [
          Column(
            children: [
              Text(t.hora,
                  style: const TextStyle(
                      fontSize: 22, fontWeight: FontWeight.w700)),
              const SizedBox(height: 4),
              Row(
                children: [
                  Icon(icono, size: 16, color: color),
                  const SizedBox(width: 4),
                  Text(etiqueta,
                      style: TextStyle(color: color, fontSize: 13)),
                ],
              ),
            ],
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(m.nombre, style: Theme.of(context).textTheme.titleMedium),
                Text(m.resumen,
                    style: const TextStyle(fontSize: 15, color: Colors.black54)),
                if (t.toma != null && t.toma!.esPendiente)
                  const Row(children: [
                    Icon(Icons.cloud_upload_outlined,
                        size: 15, color: Color(0xFF3730A3)),
                    SizedBox(width: 4),
                    Text('Por sincronizar',
                        style:
                            TextStyle(fontSize: 13, color: Color(0xFF3730A3))),
                  ])
                else if (t.toma != null)
                  Text('Registrada ${Fechas.hora(t.toma!.registradaEn)}',
                      style:
                          const TextStyle(fontSize: 13, color: Colors.black45)),
              ],
            ),
          ),
          if (guardando)
            const SizedBox(
                width: 28,
                height: 28,
                child: CircularProgressIndicator(strokeWidth: 3))
          else if (t.estado == EstadoToma.tomada)
            IconButton(
              tooltip: 'Desmarcar',
              onPressed: onDeshacer,
              icon: const Icon(Icons.undo),
            )
          else
            FilledButton(
              style: FilledButton.styleFrom(
                minimumSize: const Size(96, 48),
                backgroundColor: AppColors.acento,
              ),
              onPressed: onTomar,
              child: const Text('Tomar'),
            ),
        ],
      ),
    );
  }
}

class _TarjetaNecesidad extends StatelessWidget {
  const _TarjetaNecesidad({
    required this.m,
    required this.tomasHoy,
    required this.guardando,
    required this.onTomar,
  });

  final Medicamento m;
  final List<Toma> tomasHoy;
  final bool guardando;
  final VoidCallback onTomar;

  @override
  Widget build(BuildContext context) {
    final horas = tomasHoy.map((t) => t.horaProgramada).toList()..sort();
    return Tarjeta(
      child: Row(
        children: [
          Icon(m.tipo.icono, color: AppColors.primario, size: 32),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(m.nombre, style: Theme.of(context).textTheme.titleMedium),
                Text(m.resumen,
                    style: const TextStyle(fontSize: 15, color: Colors.black54)),
                Text(
                  horas.isEmpty
                      ? 'Hoy: ninguna toma'
                      : 'Hoy: ${horas.length} (${horas.join(', ')})',
                  style: const TextStyle(fontSize: 13, color: Colors.black45),
                ),
              ],
            ),
          ),
          if (guardando)
            const SizedBox(
                width: 28,
                height: 28,
                child: CircularProgressIndicator(strokeWidth: 3))
          else
            FilledButton(
              style: FilledButton.styleFrom(
                minimumSize: const Size(96, 48),
                backgroundColor: AppColors.primario,
              ),
              onPressed: onTomar,
              child: const Text('Tomé una'),
            ),
        ],
      ),
    );
  }
}
