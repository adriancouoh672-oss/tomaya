/// Utilidades de fechas en español sin dependencias externas.
class Fechas {
  static const _dias = [
    'lunes', 'martes', 'miércoles', 'jueves', 'viernes', 'sábado', 'domingo'
  ];
  static const _meses = [
    'enero', 'febrero', 'marzo', 'abril', 'mayo', 'junio', 'julio',
    'agosto', 'septiembre', 'octubre', 'noviembre', 'diciembre'
  ];

  static DateTime soloFecha(DateTime d) => DateTime(d.year, d.month, d.day);

  /// Días de calendario entre dos fechas (sin importar horario de verano).
  static int diasEntre(DateTime a, DateTime b) =>
      DateTime.utc(b.year, b.month, b.day)
          .difference(DateTime.utc(a.year, a.month, a.day))
          .inDays;

  /// 2026-12-08
  static String iso(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${_dos(d.month)}-${_dos(d.day)}';

  /// martes 8 de diciembre
  static String larga(DateTime d) =>
      '${_dias[d.weekday - 1]} ${d.day} de ${_meses[d.month - 1]}';

  /// 8 dic
  static String corta(DateTime d) =>
      '${d.day} ${_meses[d.month - 1].substring(0, 3)}';

  /// 14:05
  static String hora(DateTime d) => '${_dos(d.hour)}:${_dos(d.minute)}';

  /// Convierte "08:30" en (8, 30). Devuelve null si el formato es inválido.
  static (int, int)? parseHora(String texto) {
    final m = RegExp(r'^([01]\d|2[0-3]):([0-5]\d)$').firstMatch(texto);
    if (m == null) return null;
    return (int.parse(m.group(1)!), int.parse(m.group(2)!));
  }

  /// Fecha y hora de hoy (o del día dado) a la hora "HH:mm".
  static DateTime enHora(DateTime dia, String hhmm) {
    final p = parseHora(hhmm) ?? (0, 0);
    return DateTime(dia.year, dia.month, dia.day, p.$1, p.$2);
  }

  static String _dos(int n) => n.toString().padLeft(2, '0');
}
