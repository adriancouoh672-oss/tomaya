import 'medicamento.dart';

/// Una toma confirmada por el usuario (tabla `tomas`).
class Toma {
  Toma({
    required this.id,
    required this.medicamentoId,
    required this.fecha,
    required this.horaProgramada,
    required this.registradaEn,
  });

  final String id;
  final String medicamentoId;
  final DateTime fecha;
  final String horaProgramada; // "08:00"
  final DateTime registradaEn;

  bool get esPendiente => id.startsWith('pendiente:');

  Map<String, dynamic> toMap() => {
        'id': id,
        'medicamento_id': medicamentoId,
        'fecha':
            '${fecha.year.toString().padLeft(4, '0')}-${fecha.month.toString().padLeft(2, '0')}-${fecha.day.toString().padLeft(2, '0')}',
        'hora_programada': horaProgramada,
        'registrada_en': registradaEn.toUtc().toIso8601String(),
      };

  factory Toma.fromMap(Map<String, dynamic> m) => Toma(
        id: m['id'] as String,
        medicamentoId: m['medicamento_id'] as String,
        fecha: DateTime.parse(m['fecha'] as String),
        horaProgramada: m['hora_programada'] as String,
        registradaEn: DateTime.parse(m['registrada_en'] as String).toLocal(),
      );
}

enum EstadoToma { pendiente, tomada, omitida }

/// Toma calculada para la agenda de un día: medicamento + hora + estado.
/// Las omitidas no se guardan: se calculan comparando lo programado con
/// las tomas confirmadas.
class TomaDelDia {
  TomaDelDia({
    required this.medicamento,
    required this.hora,
    required this.estado,
    this.toma,
  });

  final Medicamento medicamento;
  final String hora;
  final EstadoToma estado;
  final Toma? toma;
}
