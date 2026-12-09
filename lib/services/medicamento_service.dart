import 'dart:typed_data';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../config/env.dart';
import '../models/medicamento.dart';
import '../utils/errores.dart';
import 'sin_conexion.dart';

/// Operaciones CRUD de medicamentos y fotos.
/// La seguridad real está en las políticas RLS de Supabase: aunque alguien
/// modificara la app, solo podría leer o cambiar sus propios registros.
class MedicamentoService {
  MedicamentoService._();
  static final instancia = MedicamentoService._();

  SupabaseClient get _db => Supabase.instance.client;
  static const _tabla = 'medicamentos';

  /// Lista los medicamentos. Sin internet usa la última copia guardada
  /// en el teléfono.
  Future<List<Medicamento>> listar({bool soloActivos = false}) async {
    List<Medicamento> todos;
    try {
      final filas = await _db.from(_tabla).select().order('nombre');
      todos = filas.map(Medicamento.fromMap).toList();
      SinConexion.instancia.sinRed.value = false;
      await SinConexion.instancia
          .guardarCache('medicamentos', [for (final m in todos) m.toCache()]);
    } catch (e) {
      if (!esErrorDeRed(e)) rethrow;
      final copia = await SinConexion.instancia.leerCache('medicamentos');
      if (copia == null) rethrow;
      SinConexion.instancia.sinRed.value = true;
      todos = copia.map(Medicamento.fromMap).toList();
    }
    return soloActivos ? todos.where((m) => m.activo).toList() : todos;
  }

  Future<Medicamento> crear(Medicamento m) async {
    final fila = await _db.from(_tabla).insert(m.toMap()).select().single();
    return Medicamento.fromMap(fila);
  }

  Future<Medicamento> actualizar(String id, Medicamento m) async {
    final fila = await _db
        .from(_tabla)
        .update(m.toMap())
        .eq('id', id)
        .select()
        .single();
    return Medicamento.fromMap(fila);
  }

  Future<void> eliminar(Medicamento m) async {
    await _db.from(_tabla).delete().eq('id', m.id);
    if (m.fotoPath != null) {
      try {
        await _db.storage.from(Env.bucketFotos).remove([m.fotoPath!]);
      } catch (_) {
        // Si la foto no se puede borrar no bloqueamos la eliminación.
      }
    }
  }

  /// Descuenta lo que se consume en una toma. Nunca baja de 0.
  /// Si el medicamento no lleva control de existencias, no hace nada.
  Future<Medicamento> descontarExistencias(Medicamento m) =>
      ajustarExistencias(m, -m.cantidadPorToma);

  /// Suma o resta existencias (delta negativo = consumo).
  Future<Medicamento> ajustarExistencias(Medicamento m, double delta) async {
    if (m.existencias == null) return m;
    final nuevas = (m.existencias! + delta).clamp(0, 99999).toDouble();
    final fila = await _db
        .from(_tabla)
        .update({'existencias': nuevas})
        .eq('id', m.id)
        .select()
        .single();
    return Medicamento.fromMap(fila);
  }

  /// Sube la foto a la carpeta del usuario: <user_id>/<archivo>.jpg
  /// La política de Storage solo permite escribir en la carpeta propia.
  Future<String> subirFoto(Uint8List bytes) async {
    if (bytes.lengthInBytes > 2 * 1024 * 1024) {
      throw const StorageException('La foto pesa más de 2 MB');
    }
    final uid = _db.auth.currentUser!.id;
    final ruta = '$uid/${DateTime.now().millisecondsSinceEpoch}.jpg';
    await _db.storage.from(Env.bucketFotos).uploadBinary(
          ruta,
          bytes,
          fileOptions: const FileOptions(contentType: 'image/jpeg'),
        );
    return ruta;
  }

  /// El bucket es privado: se genera un enlace temporal (1 hora).
  Future<String?> urlFoto(String? ruta) async {
    if (ruta == null) return null;
    try {
      return await _db.storage.from(Env.bucketFotos).createSignedUrl(ruta, 3600);
    } catch (_) {
      return null;
    }
  }
}
