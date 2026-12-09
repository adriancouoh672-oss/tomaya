import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/medicamento.dart';
import '../models/toma.dart';
import '../utils/errores.dart';
import '../utils/fechas.dart';
import 'sin_conexion.dart';

/// Registro y consulta de tomas, y cálculo de la agenda del día.
class TomaService {
  TomaService._();
  static final instancia = TomaService._();

  SupabaseClient get _db => Supabase.instance.client;
  static const _tabla = 'tomas';

  /// Minutos de tolerancia antes de marcar una toma como omitida.
  static const toleranciaMinutos = 60;

  /// Registra la toma. Si ya existía (mismo medicamento, día y hora) no se
  /// duplica gracias al índice único y a upsert.
  /// Devuelve true si es una toma nueva (para descontar existencias).
  Future<bool> registrar(Medicamento m, String hora, {DateTime? dia}) async {
    final fecha = Fechas.iso(dia ?? DateTime.now());
    final existente = await _db
        .from(_tabla)
        .select('id')
        .eq('medicamento_id', m.id)
        .eq('fecha', fecha)
        .eq('hora_programada', hora)
        .maybeSingle();
    if (existente != null) return false;

    await _db.from(_tabla).upsert(
      {
        'medicamento_id': m.id,
        'fecha': fecha,
        'hora_programada': hora,
      },
      onConflict: 'medicamento_id,fecha,hora_programada',
    );
    return true;
  }

  /// Deshace una toma marcada por error.
  Future<void> deshacer(Toma t) async {
    if (t.esPendiente) {
      await SinConexion.instancia
          .quitarDeCola(t.medicamentoId, Fechas.iso(t.fecha), t.horaProgramada);
      return;
    }
    await _db.from(_tabla).delete().eq('id', t.id);
    final copia = await SinConexion.instancia.leerCache('tomas');
    if (copia != null) {
      copia.removeWhere((f) => f['id'] == t.id);
      await SinConexion.instancia.guardarCache('tomas', copia);
    }
  }

  /// Tomas confirmadas entre dos fechas (inclusive), más las que están
  /// guardadas en el teléfono esperando internet. Sin conexión usa la
  /// última copia guardada.
  Future<List<Toma>> entre(DateTime desde, DateTime hasta) async {
    final d = Fechas.soloFecha(desde), h = Fechas.soloFecha(hasta);
    bool enRango(Toma t) {
      final f = Fechas.soloFecha(t.fecha);
      return !f.isBefore(d) && !f.isAfter(h);
    }

    List<Toma> tomas;
    try {
      final filas = await _db
          .from(_tabla)
          .select()
          .gte('fecha', Fechas.iso(desde))
          .lte('fecha', Fechas.iso(hasta))
          .order('fecha', ascending: false)
          .order('hora_programada');
      tomas = filas.map(Toma.fromMap).toList();
      await _actualizarCache(tomas);
    } catch (e) {
      if (!esErrorDeRed(e)) rethrow;
      final copia = await SinConexion.instancia.leerCache('tomas');
      if (copia == null) rethrow;
      SinConexion.instancia.sinRed.value = true;
      tomas = copia.map(Toma.fromMap).where(enRango).toList();
    }
    final pendientes =
        (await SinConexion.instancia.pendientes()).where(enRango);
    for (final p in pendientes) {
      final repetida = tomas.any((t) =>
          t.medicamentoId == p.medicamentoId &&
          t.horaProgramada == p.horaProgramada &&
          Fechas.soloFecha(t.fecha) == Fechas.soloFecha(p.fecha));
      if (!repetida) tomas.add(p);
    }
    return tomas;
  }

  /// Guarda en el teléfono las tomas de los últimos 31 días.
  Future<void> _actualizarCache(List<Toma> nuevas) async {
    final limite =
        Fechas.soloFecha(DateTime.now()).subtract(const Duration(days: 31));
    final porId = <String, Map<String, dynamic>>{};
    for (final f in await SinConexion.instancia.leerCache('tomas') ?? const []) {
      porId[f['id'] as String] = f;
    }
    for (final t in nuevas) {
      porId[t.id] = t.toMap();
    }
    porId.removeWhere(
        (_, f) => DateTime.parse(f['fecha'] as String).isBefore(limite));
    await SinConexion.instancia.guardarCache('tomas', porId.values.toList());
  }

  /// Agenda de un día: cada hora de cada medicamento activo con su estado.
  List<TomaDelDia> agenda(
    DateTime dia,
    List<Medicamento> meds,
    List<Toma> tomas, {
    DateTime? ahora,
  }) {
    final now = ahora ?? DateTime.now();
    final hoy = Fechas.soloFecha(dia);
    final lista = <TomaDelDia>[];
    for (final m in meds.where((m) => m.aplicaEn(hoy))) {
      for (final h in m.horas) {
        Toma? hecha;
        for (final t in tomas) {
          if (t.medicamentoId == m.id &&
              t.horaProgramada == h &&
              Fechas.soloFecha(t.fecha) == hoy) {
            hecha = t;
            break;
          }
        }
        final EstadoToma estado;
        if (hecha != null) {
          estado = EstadoToma.tomada;
        } else {
          final limite = Fechas.enHora(hoy, h)
              .add(const Duration(minutes: toleranciaMinutos));
          estado =
              now.isAfter(limite) ? EstadoToma.omitida : EstadoToma.pendiente;
        }
        lista.add(TomaDelDia(
          medicamento: m,
          hora: h,
          estado: estado,
          toma: hecha,
        ));
      }
    }
    lista.sort((a, b) => a.hora.compareTo(b.hora));
    return lista;
  }
}
