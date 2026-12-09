import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/toma.dart';

/// Funcionamiento sin internet.
///
/// - Guarda en el teléfono la última lista de medicamentos y tomas para
///   poder mostrarlas sin conexión.
/// - Guarda en una cola las tomas confirmadas sin conexión y las envía a
///   Supabase cuando vuelve la señal.
///
/// Todo se guarda por usuario: otra cuenta en el mismo teléfono no ve
/// la información de la primera.
class SinConexion {
  SinConexion._();
  static final instancia = SinConexion._();

  /// true mientras la última consulta falló por falta de red.
  final sinRed = ValueNotifier<bool>(false);

  SharedPreferences? _prefs;
  Future<SharedPreferences> get _p async =>
      _prefs ??= await SharedPreferences.getInstance();

  String get _uid => Supabase.instance.client.auth.currentUser?.id ?? 'nadie';
  String get _kCola => 'cola_tomas_$_uid';
  String _kCache(String nombre) => 'cache_${nombre}_$_uid';

  // ------------------------------------------------------------ caché

  Future<void> guardarCache(String nombre, List<Map<String, dynamic>> filas) async {
    try {
      (await _p).setString(_kCache(nombre), jsonEncode(filas));
    } catch (e) {
      debugPrint('No se pudo guardar caché $nombre: $e');
    }
  }

  Future<List<Map<String, dynamic>>?> leerCache(String nombre) async {
    final texto = (await _p).getString(_kCache(nombre));
    if (texto == null) return null;
    final lista = jsonDecode(texto) as List<dynamic>;
    return lista.map((e) => Map<String, dynamic>.from(e as Map)).toList();
  }

  // ------------------------------------------------------ cola de tomas

  Future<List<Map<String, dynamic>>> _leerCola() async {
    final texto = (await _p).getString(_kCola);
    if (texto == null) return [];
    return (jsonDecode(texto) as List<dynamic>)
        .map((e) => Map<String, dynamic>.from(e as Map))
        .toList();
  }

  Future<void> _escribirCola(List<Map<String, dynamic>> cola) async {
    (await _p).setString(_kCola, jsonEncode(cola));
  }

  /// Guarda una toma para enviarla después. Devuelve false si ya estaba.
  Future<bool> encolar(String medicamentoId, String fecha, String hora) async {
    final cola = await _leerCola();
    final existe = cola.any((t) =>
        t['medicamento_id'] == medicamentoId &&
        t['fecha'] == fecha &&
        t['hora_programada'] == hora);
    if (existe) return false;
    cola.add({
      'medicamento_id': medicamentoId,
      'fecha': fecha,
      'hora_programada': hora,
      'registrada_en': DateTime.now().toUtc().toIso8601String(),
    });
    await _escribirCola(cola);
    return true;
  }

  Future<void> quitarDeCola(String medicamentoId, String fecha, String hora) async {
    final cola = await _leerCola();
    cola.removeWhere((t) =>
        t['medicamento_id'] == medicamentoId &&
        t['fecha'] == fecha &&
        t['hora_programada'] == hora);
    await _escribirCola(cola);
  }

  Future<int> cuantasPendientes() async => (await _leerCola()).length;

  /// Tomas en cola convertidas a [Toma] para mostrarlas en pantalla.
  /// Su id empieza con "pendiente:".
  Future<List<Toma>> pendientes() async {
    final cola = await _leerCola();
    return [
      for (final t in cola)
        Toma(
          id: 'pendiente:${t['medicamento_id']}|${t['fecha']}|${t['hora_programada']}',
          medicamentoId: t['medicamento_id'] as String,
          fecha: DateTime.parse(t['fecha'] as String),
          horaProgramada: t['hora_programada'] as String,
          registradaEn: DateTime.parse(t['registrada_en'] as String).toLocal(),
        ),
    ];
  }

  /// Envía la cola a Supabase. [alEnviar] recibe el id del medicamento de
  /// cada toma enviada (para descontar existencias). Devuelve cuántas se
  /// enviaron. Si falla la red, deja el resto en la cola.
  Future<int> sincronizar(Future<void> Function(String medicamentoId) alEnviar) async {
    final cola = await _leerCola();
    if (cola.isEmpty) return 0;
    final db = Supabase.instance.client;
    var enviadas = 0;
    final restantes = <Map<String, dynamic>>[];
    for (var i = 0; i < cola.length; i++) {
      final t = cola[i];
      try {
        final existente = await db
            .from('tomas')
            .select('id')
            .eq('medicamento_id', t['medicamento_id'] as String)
            .eq('fecha', t['fecha'] as String)
            .eq('hora_programada', t['hora_programada'] as String)
            .maybeSingle();
        if (existente == null) {
          await db.from('tomas').insert(t);
          await alEnviar(t['medicamento_id'] as String);
        }
        enviadas++;
      } on PostgrestException catch (e) {
        // El medicamento ya no existe o la toma es inválida: se descarta.
        debugPrint('Toma descartada al sincronizar: ${e.message}');
      } catch (e) {
        // Sin red otra vez: guarda esta y las siguientes para después.
        restantes.addAll(cola.sublist(i));
        break;
      }
    }
    await _escribirCola(restantes);
    return enviadas;
  }
}
