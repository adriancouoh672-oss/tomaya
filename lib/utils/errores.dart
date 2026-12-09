import 'dart:async';
import 'dart:io';

import 'package:supabase_flutter/supabase_flutter.dart';

/// ¿El error se debe a que no hay internet?
bool esErrorDeRed(Object e) {
  final t = e.toString();
  return e is SocketException ||
      e is TimeoutException ||
      t.contains('SocketException') ||
      t.contains('ClientException') ||
      t.contains('Failed host lookup') ||
      t.contains('Connection refused') ||
      t.contains('Network is unreachable');
}

/// Convierte excepciones técnicas en mensajes claros para el usuario.
String mensajeDeError(Object e) {
  if (esErrorDeRed(e)) {
    return 'Sin conexión a internet. No se guardó nada; inténtalo de nuevo.';
  }
  if (e is AuthException) {
    final m = e.message.toLowerCase();
    if (m.contains('invalid login')) return 'Correo o contraseña incorrectos.';
    if (m.contains('already registered')) {
      return 'Ese correo ya tiene una cuenta. Inicia sesión.';
    }
    if (m.contains('email not confirmed')) {
      return 'Confirma tu correo antes de iniciar sesión.';
    }
    return 'Error de acceso: ${e.message}';
  }
  if (e is PostgrestException) {
    if (e.code == '23505') return 'Ese registro ya existe.';
    if (e.code == '23514') return 'Algún dato no cumple las reglas.';
    if (e.code == '42501') return 'No tienes permiso para esta operación.';
    if (e.code == 'PGRST205' || e.code == '42P01' || e.code == 'PGRST204' ||
        e.code == '42703') {
      return 'La base de datos no está actualizada. Ejecuta el script SQL '
          'en Supabase. (${e.message})';
    }
    return 'Error en la base de datos: ${e.message} (${e.code})';
  }
  if (e is StorageException) {
    return 'No se pudo guardar la foto: ${e.message}';
  }
  final detalle = e.toString();
  return 'Ocurrió un error inesperado: '
      '${detalle.length > 160 ? detalle.substring(0, 160) : detalle}';
}
