import 'dart:typed_data';

import 'package:flutter/services.dart' show rootBundle;

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/medicamento.dart';
import '../models/toma.dart';
import '../utils/fechas.dart';
import 'medicamento_service.dart';
import 'toma_service.dart';

/// Resumen de un medicamento en el periodo del reporte.
class LineaReporte {
  LineaReporte(this.medicamento, this.tomadas, this.esperadas);
  final Medicamento medicamento;
  final int tomadas;
  final int esperadas;
  int get porcentaje => esperadas == 0 ? 0 : (tomadas * 100 / esperadas).round();
}

/// Toma que debía hacerse y no se registró.
class Omision {
  Omision(this.dia, this.hora, this.medicamento);
  final DateTime dia;
  final String hora;
  final Medicamento medicamento;
}

/// Datos calculados del reporte (separados del PDF para poder probarlos).
class DatosReporte {
  DatosReporte({
    required this.desde,
    required this.hasta,
    required this.lineas,
    required this.omisiones,
    required this.necesidad,
  });
  final DateTime desde;
  final DateTime hasta;
  final List<LineaReporte> lineas;
  final List<Omision> omisiones;
  final Map<Medicamento, int> necesidad; // tomas "según necesidad"

  int get tomadas => lineas.fold(0, (s, l) => s + l.tomadas);
  int get esperadas => lineas.fold(0, (s, l) => s + l.esperadas);
  int get porcentaje => esperadas == 0 ? 0 : (tomadas * 100 / esperadas).round();
}

/// Reporte de cumplimiento en PDF para mostrar o enviar al médico.
class ReporteService {
  ReporteService._();

  static const _verde = PdfColor.fromInt(0xFF0F766E);
  static const _coral = PdfColor.fromInt(0xFFC2410C);
  static const _gris = PdfColor.fromInt(0xFF4B5563);
  static const _fondo = PdfColor.fromInt(0xFFEAF2EF);

  /// Genera el reporte de los últimos [dias] días y abre el menú de
  /// compartir de Android (WhatsApp, correo, Drive...).
  static Future<void> compartir({required int dias}) async {
    final hoy = Fechas.soloFecha(DateTime.now());
    final desde = hoy.subtract(Duration(days: dias - 1));
    final meds = await MedicamentoService.instancia.listar();
    final tomas = await TomaService.instancia.entre(desde, hoy);
    final datos = calcular(meds, tomas, desde, hoy, DateTime.now());
    final correo = Supabase.instance.client.auth.currentUser?.email ?? '';
    // Fuente con acentos y símbolos (DejaVu Sans, licencia libre).
    final base = pw.Font.ttf(await rootBundle.load('assets/fonts/DejaVuSans.ttf'));
    final negrita =
        pw.Font.ttf(await rootBundle.load('assets/fonts/DejaVuSans-Bold.ttf'));
    final bytes = await generarPdf(datos,
        paciente: correo,
        tema: pw.ThemeData.withFont(base: base, bold: negrita));
    await Printing.sharePdf(
      bytes: bytes,
      filename: 'TomaYa_reporte_${Fechas.iso(desde)}_a_${Fechas.iso(hoy)}.pdf',
    );
  }

  /// Cuenta tomas esperadas (ya vencidas), hechas y omitidas.
  static DatosReporte calcular(List<Medicamento> meds, List<Toma> tomas,
      DateTime desde, DateTime hasta, DateTime ahora) {
    final lineas = <LineaReporte>[];
    final omisiones = <Omision>[];
    final necesidad = <Medicamento, int>{};

    for (final m in meds) {
      if (m.esSegunNecesidad) {
        final n = tomas.where((t) => t.medicamentoId == m.id).length;
        if (n > 0) necesidad[m] = n;
        continue;
      }
      var esperadas = 0, hechas = 0;
      for (var d = Fechas.soloFecha(desde);
          !d.isAfter(hasta);
          d = DateTime(d.year, d.month, d.day + 1)) {
        if (!m.aplicaEn(d)) continue;
        for (final h in m.horas) {
          final tomada = tomas.any((t) =>
              t.medicamentoId == m.id &&
              t.horaProgramada == h &&
              Fechas.soloFecha(t.fecha) == d);
          final vencida = ahora.isAfter(Fechas.enHora(d, h)
              .add(const Duration(minutes: TomaService.toleranciaMinutos)));
          if (!tomada && !vencida) continue; // todavía no tocaba
          esperadas++;
          if (tomada) {
            hechas++;
          } else {
            omisiones.add(Omision(d, h, m));
          }
        }
      }
      if (esperadas > 0) lineas.add(LineaReporte(m, hechas, esperadas));
    }
    lineas.sort((a, b) => a.medicamento.nombre.compareTo(b.medicamento.nombre));
    omisiones.sort((a, b) {
      final c = b.dia.compareTo(a.dia);
      return c != 0 ? c : a.hora.compareTo(b.hora);
    });
    return DatosReporte(
      desde: desde,
      hasta: hasta,
      lineas: lineas,
      omisiones: omisiones,
      necesidad: necesidad,
    );
  }

  static Future<Uint8List> generarPdf(DatosReporte r,
      {String paciente = '', pw.ThemeData? tema}) async {
    final doc =
        pw.Document(title: 'Reporte TomaYa', author: 'TomaYa', theme: tema);
    final estiloTitulo =
        pw.TextStyle(fontSize: 13, fontWeight: pw.FontWeight.bold, color: _verde);

    doc.addPage(pw.MultiPage(
      pageFormat: PdfPageFormat.letter,
      margin: const pw.EdgeInsets.fromLTRB(40, 36, 40, 40),
      footer: (ctx) => pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          pw.Text(
            'Información registrada por el paciente en TomaYa. '
            'No sustituye la indicación médica.',
            style: const pw.TextStyle(fontSize: 8, color: _gris),
          ),
          pw.Text('Página ${ctx.pageNumber} de ${ctx.pagesCount}',
              style: const pw.TextStyle(fontSize: 8, color: _gris)),
        ],
      ),
      build: (ctx) => [
        // Encabezado
        pw.Container(
          padding: const pw.EdgeInsets.all(16),
          decoration: const pw.BoxDecoration(
            color: _verde,
            borderRadius: pw.BorderRadius.all(pw.Radius.circular(10)),
          ),
          child: pw.Row(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Expanded(
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Text('TomaYa',
                        style: pw.TextStyle(
                            fontSize: 22,
                            fontWeight: pw.FontWeight.bold,
                            color: PdfColors.white)),
                    pw.SizedBox(height: 2),
                    pw.Text('Reporte de cumplimiento de medicamentos',
                        style: const pw.TextStyle(
                            fontSize: 12, color: PdfColors.white)),
                    pw.SizedBox(height: 8),
                    pw.Text(
                        'Periodo: ${Fechas.larga(r.desde)} al ${Fechas.larga(r.hasta)}',
                        style: const pw.TextStyle(
                            fontSize: 10, color: PdfColors.white)),
                    if (paciente.isNotEmpty)
                      pw.Text('Cuenta: $paciente',
                          style: const pw.TextStyle(
                              fontSize: 10, color: PdfColors.white)),
                    pw.Text(
                        'Generado: ${Fechas.larga(DateTime.now())}, ${Fechas.hora(DateTime.now())}',
                        style: const pw.TextStyle(
                            fontSize: 10, color: PdfColors.white)),
                  ],
                ),
              ),
              pw.Column(
                children: [
                  pw.Text('${r.porcentaje}%',
                      style: pw.TextStyle(
                          fontSize: 34,
                          fontWeight: pw.FontWeight.bold,
                          color: PdfColors.white)),
                  pw.Text('${r.tomadas} de ${r.esperadas} tomas',
                      style: const pw.TextStyle(
                          fontSize: 10, color: PdfColors.white)),
                ],
              ),
            ],
          ),
        ),
        pw.SizedBox(height: 18),

        // Por medicamento
        pw.Text('Cumplimiento por medicamento', style: estiloTitulo),
        pw.SizedBox(height: 6),
        if (r.lineas.isEmpty)
          pw.Text('No hubo tomas programadas en este periodo.',
              style: const pw.TextStyle(fontSize: 10))
        else
          pw.TableHelper.fromTextArray(
            headers: ['Medicamento', 'Dosis por toma', 'Frecuencia', 'Horas',
              'Tomadas', '%'],
            data: [
              for (final l in r.lineas)
                [
                  l.medicamento.nombre,
                  l.medicamento.resumen,
                  l.medicamento.frecuenciaTexto,
                  l.medicamento.horas.join(', '),
                  '${l.tomadas} de ${l.esperadas}',
                  '${l.porcentaje}%',
                ],
            ],
            headerStyle: pw.TextStyle(
                fontSize: 9, fontWeight: pw.FontWeight.bold, color: _verde),
            headerDecoration: const pw.BoxDecoration(color: _fondo),
            cellStyle: const pw.TextStyle(fontSize: 9),
            cellAlignments: {4: pw.Alignment.centerRight, 5: pw.Alignment.centerRight},
            border: const pw.TableBorder(
                horizontalInside: pw.BorderSide(color: PdfColors.grey300, width: 0.5),
                bottom: pw.BorderSide(color: PdfColors.grey300, width: 0.5)),
            cellPadding: const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 5),
          ),
        pw.SizedBox(height: 18),

        // Según necesidad
        if (r.necesidad.isNotEmpty) ...[
          pw.Text('Medicamentos según necesidad', style: estiloTitulo),
          pw.SizedBox(height: 6),
          pw.TableHelper.fromTextArray(
            headers: ['Medicamento', 'Dosis por toma', 'Veces tomado'],
            data: [
              for (final e in r.necesidad.entries)
                [e.key.nombre, e.key.resumen, '${e.value}'],
            ],
            headerStyle: pw.TextStyle(
                fontSize: 9, fontWeight: pw.FontWeight.bold, color: _verde),
            headerDecoration: const pw.BoxDecoration(color: _fondo),
            cellStyle: const pw.TextStyle(fontSize: 9),
            cellAlignments: {2: pw.Alignment.centerRight},
            border: const pw.TableBorder(
                horizontalInside: pw.BorderSide(color: PdfColors.grey300, width: 0.5)),
          ),
          pw.SizedBox(height: 18),
        ],

        // Omisiones
        pw.Text('Tomas no registradas', style: estiloTitulo),
        pw.SizedBox(height: 6),
        if (r.omisiones.isEmpty)
          pw.Text('Ninguna. Todas las tomas del periodo se registraron.',
              style: const pw.TextStyle(fontSize: 10))
        else ...[
          pw.TableHelper.fromTextArray(
            headers: ['Fecha', 'Hora', 'Medicamento'],
            data: [
              for (final o in r.omisiones.take(60))
                [Fechas.larga(o.dia), o.hora, o.medicamento.nombre],
            ],
            headerStyle: pw.TextStyle(
                fontSize: 9, fontWeight: pw.FontWeight.bold, color: _coral),
            headerDecoration:
                const pw.BoxDecoration(color: PdfColor.fromInt(0xFFFFF1E6)),
            cellStyle: const pw.TextStyle(fontSize: 9),
            border: const pw.TableBorder(
                horizontalInside: pw.BorderSide(color: PdfColors.grey300, width: 0.5)),
          ),
          if (r.omisiones.length > 60)
            pw.Padding(
              padding: const pw.EdgeInsets.only(top: 4),
              child: pw.Text(
                  'Y ${r.omisiones.length - 60} más que no se muestran.',
                  style: const pw.TextStyle(fontSize: 9, color: _gris)),
            ),
        ],
      ],
    ));
    return doc.save();
  }
}
