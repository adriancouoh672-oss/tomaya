import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../models/medicamento.dart';
import '../services/app_state.dart';
import '../services/medicamento_service.dart';
import '../theme/app_theme.dart';
import '../utils/errores.dart';
import '../utils/fechas.dart';
import '../utils/validadores.dart';
import '../widgets/estados.dart';

/// Alta y edición de un medicamento, con foto de la caja.
class MedicamentoFormScreen extends StatefulWidget {
  const MedicamentoFormScreen({super.key, this.medicamento});

  /// null = nuevo; con valor = edición.
  final Medicamento? medicamento;

  @override
  State<MedicamentoFormScreen> createState() => _MedicamentoFormScreenState();
}

class _MedicamentoFormScreenState extends State<MedicamentoFormScreen> {
  final _form = GlobalKey<FormState>();
  late final TextEditingController _nombre;
  late final TextEditingController _dosis;
  late final TextEditingController _cantidad;
  late final TextEditingController _unidad;
  late final TextEditingController _existencias;
  late TipoMedicamento _tipo;
  late bool _controlExistencias;
  late final TextEditingController _notas;
  late List<String> _horas;
  late DateTime _inicio;
  DateTime? _fin;
  late bool _activo;
  Uint8List? _fotoNueva;
  Future<String?>? _urlFotoActual;
  bool _guardando = false;
  String? _errorHoras;
  late Frecuencia _frecuencia;
  late int _intervalo;
  late String _primeraToma;
  late Set<int> _dias;
  late final TextEditingController _cadaN;

  /// Horas que se guardarán según la frecuencia elegida.
  List<String> get _horasFinales {
    switch (_frecuencia) {
      case Frecuencia.intervalo:
        return Medicamento.generarHorasIntervalo(_primeraToma, _intervalo);
      case Frecuencia.necesidad:
        return const [];
      default:
        return _horas;
    }
  }

  bool get _esEdicion => widget.medicamento != null;

  @override
  void initState() {
    super.initState();
    final m = widget.medicamento;
    _nombre = TextEditingController(text: m?.nombre ?? '');
    _dosis = TextEditingController(text: m?.dosis ?? '');
    _tipo = m?.tipo ?? TipoMedicamento.pastilla;
    _cantidad = TextEditingController(
        text: Medicamento.numero(m?.cantidadPorToma ?? 1));
    _unidad = TextEditingController(text: m?.unidad ?? _tipo.unidad);
    _controlExistencias = m == null ? true : m.controlaExistencias;
    _existencias = TextEditingController(
        text: m?.existencias == null ? '' : Medicamento.numero(m!.existencias!));
    _notas = TextEditingController(text: m?.notas ?? '');
    _horas = List<String>.from(m?.horas ?? const <String>[]);
    _frecuencia = m?.frecuencia ?? Frecuencia.diaria;
    _intervalo = m?.intervaloHoras ?? 8;
    _primeraToma = (m != null && m.horas.isNotEmpty) ? m.horas.first : '08:00';
    _dias = {...?m?.diasSemana};
    _cadaN = TextEditingController(text: '${m?.cadaNDias ?? 2}');
    _inicio = m?.fechaInicio ?? Fechas.soloFecha(DateTime.now());
    _fin = m?.fechaFin;
    _activo = m?.activo ?? true;
    if (m?.fotoPath != null) {
      _urlFotoActual = MedicamentoService.instancia.urlFoto(m!.fotoPath);
    }
  }

  @override
  void dispose() {
    _nombre.dispose();
    _dosis.dispose();
    _cantidad.dispose();
    _unidad.dispose();
    _existencias.dispose();
    _notas.dispose();
    _cadaN.dispose();
    super.dispose();
  }

  Future<void> _agregarHora() async {
    final elegido = await showTimePicker(
      context: context,
      initialTime: const TimeOfDay(hour: 8, minute: 0),
      helpText: 'Hora de la toma',
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(alwaysUse24HourFormat: true),
        child: child!,
      ),
    );
    if (elegido == null) return;
    final h = '${elegido.hour.toString().padLeft(2, '0')}:'
        '${elegido.minute.toString().padLeft(2, '0')}';
    if (_horas.contains(h)) {
      if (mounted) mostrarMensaje(context, 'Esa hora ya está en la lista.');
      return;
    }
    if (_horas.length >= 12) {
      if (mounted) mostrarMensaje(context, 'Máximo 12 tomas por día.');
      return;
    }
    setState(() {
      _horas = [..._horas, h]..sort();
      _errorHoras = null;
    });
  }

  Future<void> _elegirPrimeraToma() async {
    final p = Fechas.parseHora(_primeraToma) ?? (8, 0);
    final elegido = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: p.$1, minute: p.$2),
      helpText: 'Primera toma del día',
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(alwaysUse24HourFormat: true),
        child: child!,
      ),
    );
    if (elegido == null) return;
    setState(() {
      _primeraToma = '${elegido.hour.toString().padLeft(2, '0')}:'
          '${elegido.minute.toString().padLeft(2, '0')}';
    });
  }

  Future<void> _elegirFecha({required bool esInicio}) async {
    final hoy = Fechas.soloFecha(DateTime.now());
    final elegido = await showDatePicker(
      context: context,
      initialDate: esInicio ? _inicio : (_fin ?? _inicio),
      firstDate: esInicio ? DateTime(hoy.year - 1) : _inicio,
      lastDate: DateTime(hoy.year + 3),
      helpText: esInicio ? 'Inicio del tratamiento' : 'Fin del tratamiento',
    );
    if (elegido == null) return;
    setState(() {
      if (esInicio) {
        _inicio = elegido;
        if (_fin != null && _fin!.isBefore(_inicio)) _fin = null;
      } else {
        _fin = elegido;
      }
    });
  }

  Future<void> _tomarFoto(ImageSource origen) async {
    try {
      final x = await ImagePicker().pickImage(
        source: origen,
        maxWidth: 1024,
        maxHeight: 1024,
        imageQuality: 70,
      );
      if (x == null) return;
      final bytes = await x.readAsBytes();
      if (bytes.lengthInBytes > 2 * 1024 * 1024) {
        if (mounted) {
          mostrarMensaje(context, 'La foto pesa más de 2 MB.', error: true);
        }
        return;
      }
      setState(() => _fotoNueva = bytes);
    } catch (e) {
      if (mounted) {
        mostrarMensaje(context, 'No se pudo abrir la cámara.', error: true);
      }
    }
  }

  Future<void> _guardar() async {
    final valido = _form.currentState!.validate();
    String? errorFrecuencia;
    if (_frecuencia == Frecuencia.diasSemana && _dias.isEmpty) {
      errorFrecuencia = 'Elige al menos un día de la semana';
    } else if (_frecuencia != Frecuencia.necesidad && _horasFinales.isEmpty) {
      errorFrecuencia = 'Agrega al menos una hora de toma';
    }
    setState(() => _errorHoras = errorFrecuencia);
    if (!valido || errorFrecuencia != null) return;

    setState(() => _guardando = true);
    try {
      final servicio = MedicamentoService.instancia;
      var fotoPath = widget.medicamento?.fotoPath;
      if (_fotoNueva != null) {
        fotoPath = await servicio.subirFoto(_fotoNueva!);
      }
      final dosis = _dosis.text.trim();
      final datos = Medicamento(
        id: widget.medicamento?.id ?? '',
        nombre: _nombre.text.trim(),
        tipo: _tipo,
        unidad: _unidad.text.trim(),
        cantidadPorToma: Validadores.leerDecimal(_cantidad.text)!,
        dosis: dosis.isEmpty ? null : dosis,
        horas: _horasFinales,
        frecuencia: _frecuencia,
        intervaloHoras:
            _frecuencia == Frecuencia.intervalo ? _intervalo : null,
        diasSemana: _frecuencia == Frecuencia.diasSemana
            ? (_dias.toList()..sort())
            : const [],
        cadaNDias: _frecuencia == Frecuencia.cadaNDias
            ? int.parse(_cadaN.text.trim())
            : null,
        existencias: _controlExistencias
            ? Validadores.leerDecimal(_existencias.text)
            : null,
        fechaInicio: _inicio,
        fechaFin: _fin,
        fotoPath: fotoPath,
        notas: _notas.text.trim().isEmpty ? null : _notas.text.trim(),
        activo: _activo,
      );
      if (_esEdicion) {
        await servicio.actualizar(widget.medicamento!.id, datos);
      } else {
        await servicio.crear(datos);
      }
    } catch (e) {
      // No se guardó: se queda en el formulario y muestra el motivo.
      debugPrint('Error al guardar medicamento: $e');
      if (mounted) {
        setState(() => _guardando = false);
        mostrarMensaje(context, mensajeDeError(e), error: true);
      }
      return;
    }

    // Ya está guardado en Supabase: refresca listas y cierra.
    AppState.avisarCambio();
    AppState.mostrar(_esEdicion
        ? 'Cambios guardados.'
        : '${_nombre.text.trim()} agregado. Programando recordatorios…');
    if (mounted) Navigator.of(context).pop(true);
    // Los recordatorios se programan después, sin bloquear.
    AppState.sincronizarEnSegundoPlano();
  }

  Future<void> _eliminar() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('¿Eliminar medicamento?'),
        content: Text('Se borrarán ${widget.medicamento!.nombre}, sus '
            'recordatorios y su historial de tomas.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancelar')),
          TextButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Eliminar',
                  style: TextStyle(color: AppColors.omitida))),
        ],
      ),
    );
    if (ok != true) return;
    setState(() => _guardando = true);
    try {
      await MedicamentoService.instancia.eliminar(widget.medicamento!);
      AppState.avisarCambio();
      if (mounted) Navigator.of(context).pop(true);
      AppState.sincronizarEnSegundoPlano();
      return;
    } catch (e) {
      if (mounted) mostrarMensaje(context, mensajeDeError(e), error: true);
    } finally {
      if (mounted) setState(() => _guardando = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(
        title: Text(_esEdicion ? 'Editar medicamento' : 'Nuevo medicamento'),
        actions: [
          if (_esEdicion)
            IconButton(
              tooltip: 'Eliminar',
              onPressed: _guardando ? null : _eliminar,
              icon: const Icon(Icons.delete_outline),
            ),
        ],
      ),
      body: Form(
        key: _form,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
          children: [
            _Foto(
              nueva: _fotoNueva,
              urlActual: _urlFotoActual,
              onCamara: () => _tomarFoto(ImageSource.camera),
              onGaleria: () => _tomarFoto(ImageSource.gallery),
            ),
            const SizedBox(height: 16),
            DropdownButtonFormField<TipoMedicamento>(
              initialValue: _tipo,
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'Tipo de medicamento'),
              items: [
                for (final tipo in TipoMedicamento.values)
                  DropdownMenuItem(
                    value: tipo,
                    child: Row(children: [
                      Icon(tipo.icono, color: AppColors.primario),
                      const SizedBox(width: 10),
                      Flexible(child: Text(tipo.etiqueta)),
                    ]),
                  ),
              ],
              onChanged: (nuevo) {
                if (nuevo == null) return;
                setState(() {
                  // Cambia la unidad sugerida solo si no la personalizó.
                  if (_unidad.text.trim().isEmpty ||
                      _unidad.text.trim() == _tipo.unidad) {
                    _unidad.text = nuevo.unidad;
                  }
                  _tipo = nuevo;
                });
              },
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _nombre,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(
                  labelText: 'Nombre', hintText: 'Ej. Paracetamol'),
              validator: Validadores.nombreMedicamento,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _dosis,
              decoration: InputDecoration(
                  labelText: 'Concentración (opcional)',
                  hintText: _tipo == TipoMedicamento.jarabe
                      ? 'Ej. 250 mg/5 ml'
                      : 'Ej. 500 mg'),
              validator: Validadores.dosis,
            ),
            const SizedBox(height: 12),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  flex: 3,
                  child: TextFormField(
                    controller: _cantidad,
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    decoration:
                        const InputDecoration(labelText: 'Cantidad por toma'),
                    validator: (v) =>
                        Validadores.decimal(v, min: 0.01, max: 1000),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  flex: 2,
                  child: TextFormField(
                    controller: _unidad,
                    decoration: const InputDecoration(labelText: 'Unidad'),
                    validator: Validadores.unidad,
                    onChanged: (_) => setState(() {}),
                  ),
                ),
              ],
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Llevar control de existencias'),
              subtitle: const Text('Te avisamos cuando se esté acabando'),
              value: _controlExistencias,
              onChanged: (v) => setState(() => _controlExistencias = v),
            ),
            if (_controlExistencias)
              TextFormField(
                controller: _existencias,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                decoration: InputDecoration(
                  labelText: 'Cantidad que tengo',
                  suffixText: _unidad.text.trim(),
                  hintText: _tipo == TipoMedicamento.jarabe
                      ? 'Ej. 120 (un frasco de 120 ml)'
                      : 'Ej. 30',
                ),
                validator: (v) => _controlExistencias
                    ? Validadores.decimal(v, min: 0, max: 99999)
                    : null,
              ),
            const SizedBox(height: 20),
            Text('¿Cada cuándo?', style: t.titleMedium),
            const SizedBox(height: 8),
            DropdownButtonFormField<Frecuencia>(
              initialValue: _frecuencia,
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'Frecuencia'),
              items: [
                for (final f in Frecuencia.values)
                  DropdownMenuItem(value: f, child: Text(f.etiqueta)),
              ],
              onChanged: (f) {
                if (f == null) return;
                setState(() {
                  _frecuencia = f;
                  _errorHoras = null;
                });
              },
            ),
            const SizedBox(height: 12),
            if (_frecuencia == Frecuencia.intervalo) ...[
              Row(
                children: [
                  Expanded(
                    child: DropdownButtonFormField<int>(
                      initialValue: _intervalo,
                      decoration: const InputDecoration(labelText: 'Cada'),
                      items: [
                        for (final h in intervalosPermitidos)
                          DropdownMenuItem(
                              value: h,
                              child: Text(h == 1 ? '1 hora' : '$h horas')),
                      ],
                      onChanged: (v) =>
                          setState(() => _intervalo = v ?? _intervalo),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                          minimumSize: const Size.fromHeight(56)),
                      onPressed: _elegirPrimeraToma,
                      icon: const Icon(Icons.schedule),
                      label: Text('Desde $_primeraToma',
                          style: const TextStyle(fontSize: 17)),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text('Tomas del día:', style: t.bodyMedium),
              Wrap(
                spacing: 8,
                runSpacing: 4,
                children: [
                  for (final h in _horasFinales)
                    Chip(label: Text(h, style: const TextStyle(fontSize: 16))),
                ],
              ),
            ],
            if (_frecuencia == Frecuencia.diasSemana) ...[
              Text('Días', style: t.bodyMedium),
              const SizedBox(height: 4),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (var d = 1; d <= 7; d++)
                    FilterChip(
                      label: Text(nombresDias[d - 1],
                          style: const TextStyle(fontSize: 16)),
                      selected: _dias.contains(d),
                      onSelected: (sel) => setState(() {
                        if (sel) {
                          _dias.add(d);
                        } else {
                          _dias.remove(d);
                        }
                        _errorHoras = null;
                      }),
                    ),
                ],
              ),
              const SizedBox(height: 12),
            ],
            if (_frecuencia == Frecuencia.cadaNDias) ...[
              TextFormField(
                controller: _cadaN,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Cada cuántos días',
                  helperText: 'Cuenta a partir de la fecha de inicio',
                ),
                validator: (v) => _frecuencia == Frecuencia.cadaNDias
                    ? Validadores.entero(v, min: 2, max: 30)
                    : null,
              ),
              const SizedBox(height: 12),
            ],
            if (_frecuencia == Frecuencia.necesidad)
              const Padding(
                padding: EdgeInsets.only(bottom: 8),
                child: Text(
                  'No hay recordatorios. Cada vez que lo tomes, regístralo '
                  'en Hoy con el botón “Tomé una”.',
                  style: TextStyle(fontSize: 16),
                ),
              ),
            if (_frecuencia == Frecuencia.diaria ||
                _frecuencia == Frecuencia.diasSemana ||
                _frecuencia == Frecuencia.cadaNDias) ...[
              Text('Horas de toma', style: t.bodyMedium),
              const SizedBox(height: 4),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final h in _horas)
                    InputChip(
                      label: Text(h, style: const TextStyle(fontSize: 17)),
                      onDeleted: () => setState(
                          () => _horas = _horas.where((x) => x != h).toList()),
                    ),
                  ActionChip(
                    avatar: const Icon(Icons.add_alarm),
                    label: const Text('Agregar hora',
                        style: TextStyle(fontSize: 17)),
                    onPressed: _agregarHora,
                  ),
                ],
              ),
            ],
            if (_errorHoras != null)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(_errorHoras!,
                    style: const TextStyle(color: AppColors.omitida)),
              ),
            const SizedBox(height: 20),
            Text('Tratamiento', style: t.titleMedium),
            const SizedBox(height: 4),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.event),
              title: const Text('Inicio'),
              trailing: Text(Fechas.corta(_inicio),
                  style: const TextStyle(fontSize: 17)),
              onTap: () => _elegirFecha(esInicio: true),
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.event_busy),
              title: const Text('Fin (opcional)'),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(_fin == null ? 'Sin fecha' : Fechas.corta(_fin!),
                      style: const TextStyle(fontSize: 17)),
                  if (_fin != null)
                    IconButton(
                      tooltip: 'Quitar fecha de fin',
                      icon: const Icon(Icons.close),
                      onPressed: () => setState(() => _fin = null),
                    ),
                ],
              ),
              onTap: () => _elegirFecha(esInicio: false),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Recordatorios activos'),
              subtitle: const Text('Desactívalo para pausar sin borrar'),
              value: _activo,
              onChanged: (v) => setState(() => _activo = v),
            ),
            const SizedBox(height: 8),
            TextFormField(
              controller: _notas,
              maxLines: 2,
              maxLength: 200,
              decoration: const InputDecoration(
                  labelText: 'Notas (opcional)',
                  hintText: 'Ej. Tomar con alimentos'),
            ),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: _guardando ? null : _guardar,
              child: _guardando
                  ? const SizedBox(
                      width: 24,
                      height: 24,
                      child: CircularProgressIndicator(
                          strokeWidth: 3, color: Colors.white))
                  : const Text('Guardar'),
            ),
          ],
        ),
      ),
    );
  }
}

class _Foto extends StatelessWidget {
  const _Foto({
    required this.nueva,
    required this.urlActual,
    required this.onCamara,
    required this.onGaleria,
  });

  final Uint8List? nueva;
  final Future<String?>? urlActual;
  final VoidCallback onCamara;
  final VoidCallback onGaleria;

  @override
  Widget build(BuildContext context) {
    Widget imagen;
    if (nueva != null) {
      imagen = Image.memory(nueva!, fit: BoxFit.cover);
    } else if (urlActual != null) {
      imagen = FutureBuilder<String?>(
        future: urlActual,
        builder: (context, snap) {
          if (snap.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          final url = snap.data;
          if (url == null) return const _SinFoto(texto: 'Foto no disponible');
          return Image.network(
            url,
            fit: BoxFit.cover,
            errorBuilder: (_, __, ___) =>
                const _SinFoto(texto: 'Foto no disponible'),
          );
        },
      );
    } else {
      imagen = const _SinFoto(texto: 'Foto de la caja (opcional)');
    }

    return Column(
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(16),
          child: SizedBox(height: 170, width: double.infinity, child: imagen),
        ),
        const SizedBox(height: 8),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            TextButton.icon(
              onPressed: onCamara,
              icon: const Icon(Icons.photo_camera),
              label: const Text('Cámara'),
            ),
            const SizedBox(width: 8),
            TextButton.icon(
              onPressed: onGaleria,
              icon: const Icon(Icons.photo_library_outlined),
              label: const Text('Galería'),
            ),
          ],
        ),
      ],
    );
  }
}

class _SinFoto extends StatelessWidget {
  const _SinFoto({required this.texto});
  final String texto;

  @override
  Widget build(BuildContext context) {
    return Container(
      color: AppColors.primario.withValues(alpha: 0.08),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.add_a_photo_outlined,
                size: 40, color: AppColors.primario),
            const SizedBox(height: 6),
            Text(texto, style: const TextStyle(color: AppColors.primario)),
          ],
        ),
      ),
    );
  }
}
