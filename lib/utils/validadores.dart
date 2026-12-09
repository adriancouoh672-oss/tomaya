/// Validaciones de formularios. Las mismas reglas existen también como
/// CHECK en la base de datos (supabase/schema.sql), porque validar solo en
/// la app no es suficiente.
class Validadores {
  static String? correo(String? v) {
    final t = v?.trim() ?? '';
    if (t.isEmpty) return 'Escribe tu correo';
    if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(t)) {
      return 'El correo no es válido';
    }
    return null;
  }

  static String? contrasena(String? v) {
    final t = v ?? '';
    if (t.isEmpty) return 'Escribe tu contraseña';
    if (t.length < 8) return 'Mínimo 8 caracteres';
    return null;
  }

  static String? nombreMedicamento(String? v) {
    final t = v?.trim() ?? '';
    if (t.isEmpty) return 'Escribe el nombre del medicamento';
    if (t.length > 80) return 'Máximo 80 caracteres';
    return null;
  }

  /// Concentración opcional: "500 mg", "250 mg/5 ml".
  static String? dosis(String? v) {
    final t = v?.trim() ?? '';
    if (t.length > 40) return 'Máximo 40 caracteres';
    return null;
  }

  static String? unidad(String? v) {
    final t = v?.trim() ?? '';
    if (t.isEmpty) return 'Escribe la unidad';
    if (t.length > 20) return 'Máximo 20 caracteres';
    return null;
  }

  /// Convierte "2,5" o "2.5" en 2.5. Devuelve null si no es número.
  static double? leerDecimal(String? v) =>
      double.tryParse((v ?? '').trim().replaceAll(',', '.'));

  static String? decimal(String? v, {required double min, required double max}) {
    final n = leerDecimal(v);
    if (n == null) return 'Escribe un número';
    if (n < min || n > max) {
      return 'Debe estar entre ${_fmt(min)} y ${_fmt(max)}';
    }
    return null;
  }

  static String _fmt(double n) =>
      n == n.roundToDouble() ? n.toInt().toString() : n.toString();

  static String? entero(String? v, {required int min, required int max}) {
    final n = int.tryParse(v?.trim() ?? '');
    if (n == null) return 'Escribe un número';
    if (n < min || n > max) return 'Debe estar entre $min y $max';
    return null;
  }
}
