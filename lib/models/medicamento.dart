import 'package:flutter/material.dart';

import '../utils/fechas.dart';

/// Tipos de medicamento con su unidad sugerida e ícono.
enum TipoMedicamento {
  pastilla('pastilla', 'Pastilla / tableta', 'pza', Icons.medication),
  capsula('capsula', 'Cápsula', 'cáps', Icons.medication_outlined),
  jarabe('jarabe', 'Jarabe / suspensión', 'ml', Icons.medication_liquid),
  gotas('gotas', 'Gotas', 'gotas', Icons.water_drop_outlined),
  inyeccion('inyeccion', 'Inyección', 'ml', Icons.vaccines),
  crema('crema', 'Crema / pomada', 'aplicación', Icons.healing),
  inhalador('inhalador', 'Inhalador', 'disparos', Icons.air),
  sobre('sobre', 'Sobre / polvo', 'sobre', Icons.inventory_2_outlined),
  otro('otro', 'Otro', 'dosis', Icons.medical_services_outlined);

  const TipoMedicamento(this.clave, this.etiqueta, this.unidad, this.icono);

  final String clave; // valor guardado en la base de datos
  final String etiqueta; // texto visible
  final String unidad; // unidad sugerida
  final IconData icono;

  static TipoMedicamento desde(String? clave) => TipoMedicamento.values
      .firstWhere((t) => t.clave == clave, orElse: () => pastilla);
}

/// Cada cuánto se toma un medicamento.
enum Frecuencia {
  diaria('diaria', 'Diario a horas fijas'),
  intervalo('intervalo', 'Cada cierto número de horas'),
  diasSemana('dias_semana', 'Días específicos de la semana'),
  cadaNDias('cada_n_dias', 'Cada cierto número de días'),
  necesidad('necesidad', 'Solo cuando lo necesite');

  const Frecuencia(this.clave, this.etiqueta);
  final String clave;
  final String etiqueta;

  static Frecuencia desde(String? clave) => Frecuencia.values
      .firstWhere((f) => f.clave == clave, orElse: () => diaria);
}

/// Intervalos permitidos para "cada X horas" (dividen exacto el día,
/// así las horas se repiten igual todos los días).
const intervalosPermitidos = [1, 2, 3, 4, 6, 8, 12, 24];

const nombresDias = ['Lun', 'Mar', 'Mié', 'Jue', 'Vie', 'Sáb', 'Dom'];

/// Un medicamento registrado por el usuario (tabla `medicamentos`).
class Medicamento {
  Medicamento({
    required this.id,
    required this.nombre,
    required this.tipo,
    required this.unidad,
    required this.cantidadPorToma,
    required this.horas,
    required this.fechaInicio,
    this.dosis,
    this.existencias,
    this.fechaFin,
    this.fotoPath,
    this.notas,
    this.activo = true,
    this.frecuencia = Frecuencia.diaria,
    this.intervaloHoras,
    this.diasSemana = const [],
    this.cadaNDias,
  });

  final String id;
  final String nombre;
  final TipoMedicamento tipo;
  final String unidad; // "pza", "ml", "gotas"...
  final double cantidadPorToma; // p. ej. 1 pza, 5 ml, 0.5 pza
  final String? dosis; // concentración opcional: "500 mg", "250 mg/5 ml"
  final List<String> horas; // "08:00", "20:00"
  final double? existencias; // null = sin control de existencias
  final DateTime fechaInicio;
  final DateTime? fechaFin;
  final String? fotoPath; // ruta en Supabase Storage
  final String? notas;
  final bool activo;
  final Frecuencia frecuencia;
  final int? intervaloHoras; // solo para Frecuencia.intervalo
  final List<int> diasSemana; // 1 = lunes ... 7 = domingo
  final int? cadaNDias; // solo para Frecuencia.cadaNDias

  factory Medicamento.fromMap(Map<String, dynamic> m) {
    final horas = (m['horas'] as List<dynamic>? ?? const [])
        .map((e) => e.toString())
        .toList()
      ..sort();
    final tipo = TipoMedicamento.desde(m['tipo'] as String?);
    final dosis = (m['dosis'] as String?)?.trim();
    return Medicamento(
      id: m['id'] as String,
      nombre: m['nombre'] as String,
      tipo: tipo,
      unidad: (m['unidad'] as String?) ?? tipo.unidad,
      cantidadPorToma: (m['unidades_por_toma'] as num?)?.toDouble() ?? 1,
      dosis: (dosis == null || dosis.isEmpty) ? null : dosis,
      horas: horas,
      existencias: (m['existencias'] as num?)?.toDouble(),
      fechaInicio: DateTime.parse(m['fecha_inicio'] as String),
      fechaFin: m['fecha_fin'] == null
          ? null
          : DateTime.parse(m['fecha_fin'] as String),
      fotoPath: m['foto_path'] as String?,
      notas: m['notas'] as String?,
      activo: m['activo'] as bool? ?? true,
      frecuencia: Frecuencia.desde(m['frecuencia'] as String?),
      intervaloHoras: (m['intervalo_horas'] as num?)?.toInt(),
      diasSemana: (m['dias_semana'] as List<dynamic>? ?? const [])
          .map((e) => (e as num).toInt())
          .toList()
        ..sort(),
      cadaNDias: (m['cada_n_dias'] as num?)?.toInt(),
    );
  }

  /// Datos para insertar o actualizar. `user_id` lo pone la base de datos
  /// (default auth.uid()) y las políticas RLS lo verifican.
  Map<String, dynamic> toMap() => {
        'nombre': nombre,
        'tipo': tipo.clave,
        'unidad': unidad,
        'unidades_por_toma': cantidadPorToma,
        'dosis': dosis,
        'horas': horas,
        'existencias': existencias,
        'fecha_inicio': Fechas.iso(fechaInicio),
        'fecha_fin': fechaFin == null ? null : Fechas.iso(fechaFin!),
        'foto_path': fotoPath,
        'notas': notas,
        'activo': activo,
        'frecuencia': frecuencia.clave,
        'intervalo_horas':
            frecuencia == Frecuencia.intervalo ? intervaloHoras : null,
        'dias_semana':
            frecuencia == Frecuencia.diasSemana ? diasSemana : null,
        'cada_n_dias': frecuencia == Frecuencia.cadaNDias ? cadaNDias : null,
      };

  /// Copia completa (con id) para guardar en el teléfono.
  Map<String, dynamic> toCache() => {
        'id': id,
        ...toMap(),
        'fecha_inicio': Fechas.iso(fechaInicio),
      };

  Medicamento conExistencias(double? nuevas) => Medicamento(
        id: id,
        nombre: nombre,
        tipo: tipo,
        unidad: unidad,
        cantidadPorToma: cantidadPorToma,
        dosis: dosis,
        horas: horas,
        existencias: nuevas,
        fechaInicio: fechaInicio,
        fechaFin: fechaFin,
        fotoPath: fotoPath,
        notas: notas,
        activo: activo,
        frecuencia: frecuencia,
        intervaloHoras: intervaloHoras,
        diasSemana: diasSemana,
        cadaNDias: cadaNDias,
      );

  /// ¿Debe tomarse este medicamento en la fecha indicada?
  bool aplicaEn(DateTime dia) {
    if (!activo) return false;
    final d = Fechas.soloFecha(dia);
    if (d.isBefore(Fechas.soloFecha(fechaInicio))) return false;
    if (fechaFin != null && d.isAfter(Fechas.soloFecha(fechaFin!))) {
      return false;
    }
    switch (frecuencia) {
      case Frecuencia.diaria:
      case Frecuencia.intervalo:
        return true;
      case Frecuencia.diasSemana:
        return diasSemana.contains(d.weekday);
      case Frecuencia.cadaNDias:
        final n = cadaNDias ?? 1;
        final dias = Fechas.diasEntre(Fechas.soloFecha(fechaInicio), d);
        return dias % n == 0;
      case Frecuencia.necesidad:
        return false; // no tiene horario: no entra en la agenda
    }
  }

  bool get esSegunNecesidad => frecuencia == Frecuencia.necesidad;

  /// "Diario", "Cada 8 horas", "Lun, Mié, Vie", "Cada 3 días"...
  String get frecuenciaTexto {
    switch (frecuencia) {
      case Frecuencia.diaria:
        return 'Diario';
      case Frecuencia.intervalo:
        return 'Cada ${intervaloHoras ?? 24} horas';
      case Frecuencia.diasSemana:
        if (diasSemana.length == 7) return 'Todos los días';
        return diasSemana.map((d) => nombresDias[d - 1]).join(', ');
      case Frecuencia.cadaNDias:
        return 'Cada ${cadaNDias ?? 2} días';
      case Frecuencia.necesidad:
        return 'Según necesidad';
    }
  }

  /// Horas de un día para "cada X horas" a partir de la primera toma.
  /// generarHorasIntervalo('07:00', 8) -> ['07:00', '15:00', '23:00']
  static List<String> generarHorasIntervalo(String primera, int cadaHoras) {
    final p = Fechas.parseHora(primera);
    if (p == null || cadaHoras <= 0 || 24 % cadaHoras != 0) return [];
    final inicio = p.$1 * 60 + p.$2;
    final lista = <String>[];
    for (var k = 0; k < 24 ~/ cadaHoras; k++) {
      final total = (inicio + k * cadaHoras * 60) % (24 * 60);
      final h = (total ~/ 60).toString().padLeft(2, '0');
      final mm = (total % 60).toString().padLeft(2, '0');
      lista.add('$h:$mm');
    }
    lista.sort();
    return lista;
  }

  /// "5 ml", "1 pza", "0.5 pza"
  String get cantidadTexto => '${numero(cantidadPorToma)} $unidad';

  /// Texto corto para tarjetas: "250 mg/5 ml · 5 ml"
  String get resumen =>
      dosis == null ? cantidadTexto : '$dosis · $cantidadTexto';

  bool get controlaExistencias => existencias != null;

  /// Cantidad promedio que se consume por día.
  double get consumoDiario {
    final porDia = cantidadPorToma * horas.length;
    switch (frecuencia) {
      case Frecuencia.diasSemana:
        return porDia * diasSemana.length / 7;
      case Frecuencia.cadaNDias:
        return porDia / (cadaNDias ?? 1);
      case Frecuencia.necesidad:
        return 0; // no se puede estimar
      default:
        return porDia;
    }
  }

  /// Días que alcanzan las existencias (null si no se lleva control).
  int? get diasRestantes {
    if (existencias == null) return null;
    if (consumoDiario <= 0) return 999;
    return (existencias! / consumoDiario).floor();
  }

  /// Aviso cuando quedan existencias para 3 días o menos.
  bool get existenciasBajas {
    final d = diasRestantes;
    return d != null && d <= 3;
  }

  /// Muestra 1 en lugar de 1.0 y 0.5 en lugar de 0.50.
  static String numero(double n) {
    if (n == n.roundToDouble()) return n.toInt().toString();
    return n.toStringAsFixed(2).replaceFirst(RegExp(r'0+$'), '');
  }
}
