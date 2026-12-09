/// Configuración leída en tiempo de compilación.
///
/// Los valores se pasan con:
///   flutter run --dart-define-from-file=env.json
///   flutter build apk --release --dart-define-from-file=env.json
///
/// env.json NO se sube al repositorio (está en .gitignore).
/// Solo se usa la clave pública "anon". Nunca la service_role.
class Env {
  static const supabaseUrl = String.fromEnvironment('SUPABASE_URL');
  static const supabaseAnonKey = String.fromEnvironment('SUPABASE_ANON_KEY');

  /// Zona horaria usada para programar recordatorios.
  /// México no aplica horario de verano desde 2022.
  static const zonaHoraria = String.fromEnvironment(
    'ZONA_HORARIA',
    defaultValue: 'America/Mexico_City',
  );

  /// Nombre del bucket privado donde se guardan las fotos de las cajas.
  static const bucketFotos = 'fotos-medicamentos';

  static bool get configurado =>
      supabaseUrl.isNotEmpty && supabaseAnonKey.isNotEmpty;
}
