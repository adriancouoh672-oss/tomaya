import 'package:flutter_test/flutter_test.dart';
import 'package:tomaya/models/medicamento.dart';
import 'package:tomaya/models/toma.dart';
import 'package:tomaya/services/reporte_service.dart';
import 'package:tomaya/services/toma_service.dart';
import 'package:tomaya/utils/fechas.dart';
import 'package:tomaya/utils/validadores.dart';

Medicamento med({
  List<String> horas = const ['08:00', '20:00'],
  double? existencias = 30,
  DateTime? inicio,
  DateTime? fin,
  bool activo = true,
}) =>
    Medicamento(
      id: 'm1',
      nombre: 'Metformina',
      dosis: '500 mg',
      tipo: TipoMedicamento.pastilla,
      unidad: 'pza',
      cantidadPorToma: 1,
      horas: horas,
      existencias: existencias,
      fechaInicio: inicio ?? DateTime(2026, 12, 1),
      fechaFin: fin,
      activo: activo,
    );

void main() {
  final dia = DateTime(2026, 12, 8);

  group('Agenda del día', () {
    test('una toma confirmada aparece como tomada', () {
      final tomas = [
        Toma(
          id: 't1',
          medicamentoId: 'm1',
          fecha: dia,
          horaProgramada: '08:00',
          registradaEn: DateTime(2026, 12, 8, 8, 5),
        ),
      ];
      final agenda = TomaService.instancia
          .agenda(dia, [med()], tomas, ahora: DateTime(2026, 12, 8, 12));
      expect(agenda.length, 2);
      expect(agenda[0].estado, EstadoToma.tomada);
      expect(agenda[1].estado, EstadoToma.pendiente);
    });

    test('pasada la tolerancia sin confirmar queda omitida', () {
      final agenda = TomaService.instancia
          .agenda(dia, [med()], [], ahora: DateTime(2026, 12, 8, 9, 30));
      expect(agenda[0].estado, EstadoToma.omitida);
    });

    test('medicamento con tratamiento terminado no aparece', () {
      final agenda = TomaService.instancia.agenda(
          dia, [med(fin: DateTime(2026, 12, 5))], [],
          ahora: DateTime(2026, 12, 8, 7));
      expect(agenda, isEmpty);
    });

    test('medicamento pausado no aparece', () {
      final agenda = TomaService.instancia
          .agenda(dia, [med(activo: false)], [], ahora: dia);
      expect(agenda, isEmpty);
    });
  });

  group('Existencias', () {
    test('avisa cuando alcanzan para 3 días o menos', () {
      expect(med(existencias: 6).existenciasBajas, isTrue); // 3 días
      expect(med(existencias: 8).existenciasBajas, isFalse); // 4 días
    });

    test('sin control de existencias no avisa', () {
      expect(med(existencias: null).existenciasBajas, isFalse);
    });

    test('jarabe con decimales', () {
      final j = Medicamento(
        id: 'j1',
        nombre: 'Ambroxol',
        tipo: TipoMedicamento.jarabe,
        unidad: 'ml',
        cantidadPorToma: 7.5,
        horas: const ['08:00', '20:00'],
        existencias: 120,
        fechaInicio: DateTime(2026, 12, 1),
      );
      expect(j.cantidadTexto, '7.5 ml');
      expect(j.diasRestantes, 8); // 120 / 15
      expect(TipoMedicamento.desde('gotas'), TipoMedicamento.gotas);
    });
  });

  group('Frecuencias', () {
    Medicamento conFrecuencia(Frecuencia f,
            {List<int> dias = const [], int? cadaN, List<String>? horas}) =>
        Medicamento(
          id: 'f1',
          nombre: 'X',
          tipo: TipoMedicamento.pastilla,
          unidad: 'pza',
          cantidadPorToma: 1,
          horas: horas ?? const ['09:00'],
          fechaInicio: DateTime(2026, 12, 7), // lunes
          frecuencia: f,
          diasSemana: dias,
          cadaNDias: cadaN,
        );

    test('cada 8 horas genera 3 tomas', () {
      expect(Medicamento.generarHorasIntervalo('07:00', 8),
          ['07:00', '15:00', '23:00']);
      expect(Medicamento.generarHorasIntervalo('22:30', 12),
          ['10:30', '22:30']);
      expect(Medicamento.generarHorasIntervalo('08:00', 5), isEmpty);
    });

    test('días de la semana', () {
      final m = conFrecuencia(Frecuencia.diasSemana, dias: [1, 3, 5]);
      expect(m.aplicaEn(DateTime(2026, 12, 7)), isTrue); // lunes
      expect(m.aplicaEn(DateTime(2026, 12, 8)), isFalse); // martes
      expect(m.aplicaEn(DateTime(2026, 12, 9)), isTrue); // miércoles
      expect(m.frecuenciaTexto, 'Lun, Mié, Vie');
    });

    test('cada 3 días desde el inicio', () {
      final m = conFrecuencia(Frecuencia.cadaNDias, cadaN: 3);
      expect(m.aplicaEn(DateTime(2026, 12, 7)), isTrue);
      expect(m.aplicaEn(DateTime(2026, 12, 8)), isFalse);
      expect(m.aplicaEn(DateTime(2026, 12, 10)), isTrue);
      expect(m.aplicaEn(DateTime(2027, 1, 6)), isTrue); // 30 días después
    });

    test('según necesidad no entra en la agenda', () {
      final m = conFrecuencia(Frecuencia.necesidad, horas: const []);
      final agenda = TomaService.instancia
          .agenda(DateTime(2026, 12, 8), [m], [], ahora: DateTime(2026, 12, 8));
      expect(agenda, isEmpty);
      expect(m.existenciasBajas, isFalse);
    });
  });

  group('Copia sin conexión', () {
    test('medicamento se guarda y se recupera igual', () {
      final m = Medicamento(
        id: 'c1',
        nombre: 'Vit D',
        tipo: TipoMedicamento.gotas,
        unidad: 'gotas',
        cantidadPorToma: 5,
        horas: const ['09:00'],
        fechaInicio: DateTime(2026, 12, 7),
        frecuencia: Frecuencia.diasSemana,
        diasSemana: const [1, 4],
        existencias: 200,
      );
      final r = Medicamento.fromMap(m.toCache());
      expect(r.id, 'c1');
      expect(r.tipo, TipoMedicamento.gotas);
      expect(r.diasSemana, [1, 4]);
      expect(r.existencias, 200);
      expect(r.fechaInicio, DateTime(2026, 12, 7));
    });

    test('toma pendiente se reconoce', () {
      final t = Toma(
        id: 'pendiente:m1|2026-12-08|08:00',
        medicamentoId: 'm1',
        fecha: DateTime(2026, 12, 8),
        horaProgramada: '08:00',
        registradaEn: DateTime(2026, 12, 8, 8, 2),
      );
      expect(t.esPendiente, isTrue);
      final r = Toma.fromMap(t.toMap());
      expect(r.fecha, DateTime(2026, 12, 8));
      expect(r.horaProgramada, '08:00');
    });
  });

  group('Reporte PDF', () {
    test('calcula cumplimiento y omisiones', () {
      final m = med(); // 08:00 y 20:00
      final tomas = [
        Toma(
            id: 't1',
            medicamentoId: 'm1',
            fecha: DateTime(2026, 12, 7),
            horaProgramada: '08:00',
            registradaEn: DateTime(2026, 12, 7, 8)),
        Toma(
            id: 't2',
            medicamentoId: 'm1',
            fecha: DateTime(2026, 12, 7),
            horaProgramada: '20:00',
            registradaEn: DateTime(2026, 12, 7, 20)),
        Toma(
            id: 't3',
            medicamentoId: 'm1',
            fecha: DateTime(2026, 12, 8),
            horaProgramada: '08:00',
            registradaEn: DateTime(2026, 12, 8, 8)),
      ];
      final r = ReporteService.calcular([m], tomas, DateTime(2026, 12, 7),
          DateTime(2026, 12, 8), DateTime(2026, 12, 8, 23));
      expect(r.esperadas, 4);
      expect(r.tomadas, 3);
      expect(r.porcentaje, 75);
      expect(r.omisiones.single.hora, '20:00');
    });

    test('genera un PDF válido', () async {
      final r = ReporteService.calcular([med()], [], DateTime(2026, 12, 7),
          DateTime(2026, 12, 8), DateTime(2026, 12, 8, 23));
      final bytes = await ReporteService.generarPdf(r, paciente: 'ana@correo.com');
      expect(String.fromCharCodes(bytes.take(4)), '%PDF');
    });
  });

  group('Validaciones', () {
    test('horas', () {
      expect(Fechas.parseHora('08:30'), (8, 30));
      expect(Fechas.parseHora('24:00'), isNull);
      expect(Fechas.parseHora('8:30'), isNull);
    });

    test('formulario', () {
      expect(Validadores.nombreMedicamento(''), isNotNull);
      expect(Validadores.entero('0', min: 1, max: 20), isNotNull);
      expect(Validadores.entero('2', min: 1, max: 20), isNull);
      expect(Validadores.correo('ana@correo.com'), isNull);
      expect(Validadores.correo('ana@'), isNotNull);
    });
  });
}
