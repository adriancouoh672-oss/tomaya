import 'package:flutter/material.dart';

import '../models/medicamento.dart';
import '../services/app_state.dart';
import '../services/medicamento_service.dart';
import '../theme/app_theme.dart';
import '../utils/errores.dart';
import '../widgets/estados.dart';
import 'medicamento_detalle_screen.dart';
import 'medicamento_form_screen.dart';

/// Lista de medicamentos registrados.
class MedicamentosScreen extends StatefulWidget {
  const MedicamentosScreen({super.key});

  @override
  State<MedicamentosScreen> createState() => _MedicamentosScreenState();
}

class _MedicamentosScreenState extends State<MedicamentosScreen> {
  late Future<List<Medicamento>> _meds;

  @override
  void initState() {
    super.initState();
    _meds = MedicamentoService.instancia.listar();
    AppState.cambios.addListener(_recargar);
  }

  @override
  void dispose() {
    AppState.cambios.removeListener(_recargar);
    super.dispose();
  }

  void _recargar() {
    if (mounted) {
      setState(() {
      _meds = MedicamentoService.instancia.listar();
    });
    }
  }

  Future<void> _abrirDetalle(Medicamento m) async {
    await Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => MedicamentoDetalleScreen(medicamento: m)),
    );
    AppState.avisarCambio();
  }

  Future<void> _abrirFormulario([Medicamento? m]) async {
    final cambio = await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => MedicamentoFormScreen(medicamento: m)),
    );
    if (cambio == true) AppState.avisarCambio();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Medicamentos')),
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'fab_medicamentos', // etiqueta única: dos botones flotantes conviven
        onPressed: () => _abrirFormulario(),
        backgroundColor: AppColors.acento,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add),
        label: const Text('Agregar', style: TextStyle(fontSize: 17)),
      ),
      body: FutureBuilder<List<Medicamento>>(
        future: _meds,
        builder: (context, snap) {
          if (snap.connectionState == ConnectionState.waiting &&
              !snap.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snap.hasError) {
            return VistaError(
                mensaje: mensajeDeError(snap.error!), reintentar: _recargar);
          }
          final meds = snap.data!;
          if (meds.isEmpty) {
            return EstadoVacio(
              icono: Icons.medication_outlined,
              titulo: 'Aún no tienes medicamentos',
              mensaje: 'Registra el primero con su dosis y horario, y te '
                  'avisaremos a la hora de cada toma.',
              accion: () => _abrirFormulario(),
              textoAccion: 'Agregar medicamento',
            );
          }
          return RefreshIndicator(
            onRefresh: () async {
              _recargar();
              await _meds;
            },
            child: ListView.builder(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 96),
              itemCount: meds.length,
              itemBuilder: (context, i) => _TarjetaMedicamento(
                m: meds[i],
                onTap: () => _abrirDetalle(meds[i]),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _TarjetaMedicamento extends StatelessWidget {
  const _TarjetaMedicamento({required this.m, required this.onTap});
  final Medicamento m;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Tarjeta(
      onTap: onTap,
      child: Row(
        children: [
          CircleAvatar(
            radius: 26,
            backgroundColor: m.activo
                ? AppColors.primario.withValues(alpha: 0.12)
                : Colors.grey.shade200,
            child: Icon(m.tipo.icono,
                color: m.activo ? AppColors.primario : Colors.grey),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(m.nombre, style: Theme.of(context).textTheme.titleMedium),
                Text('${m.tipo.etiqueta} · ${m.resumen}',
                    style: const TextStyle(fontSize: 15, color: Colors.black54)),
                Text(
                    m.esSegunNecesidad
                        ? 'Según necesidad'
                        : '${m.frecuenciaTexto} · ${m.horas.join(', ')}',
                    style: const TextStyle(fontSize: 15, color: Colors.black54)),
                const SizedBox(height: 4),
                Text(
                  m.activo
                      ? (m.controlaExistencias
                          ? 'Quedan ${Medicamento.numero(m.existencias!)} '
                              '${m.unidad} · ${m.diasRestantes} día(s)'
                          : 'Sin control de existencias')
                      : 'Pausado',
                  style: TextStyle(
                    fontSize: 14,
                    color: m.existenciasBajas && m.activo
                        ? AppColors.acento
                        : Colors.black45,
                    fontWeight: m.existenciasBajas && m.activo
                        ? FontWeight.w600
                        : FontWeight.normal,
                  ),
                ),
              ],
            ),
          ),
          const Icon(Icons.chevron_right),
        ],
      ),
    );
  }
}
