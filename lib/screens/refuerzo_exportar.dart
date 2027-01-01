import 'package:flutter/material.dart' show Color, Colors;
import 'package:flutter/services.dart' show Uint8List, rootBundle;
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../data/cuenta.dart' show FirmaDocente;
import '../data/firma_exportar.dart';
import '../data/refuerzo.dart';
import '../data/registro.dart' show tituloNombre;

const _tinta = Color(0xFF1F1B2E);
const _gris = Color(0xFF6E6A80);
const _naranja = Color(0xFFD97706);
const _rojo = Color(0xFFC2334A);
const _ambar = Color(0xFFB8690B);

PdfColor _pdf(Color c) => PdfColor(c.r, c.g, c.b);
PdfColor _suave(Color c, double t) => _pdf(Color.lerp(c, Colors.white, t)!);

typedef GrupoPdf = ({
  String codigo,
  String titulo,
  Color color,
  String meta,
  List<String> actividades,
  String cuando,
  List<EnRefuerzo> estudiantes,
});

/// Hoja de trabajo del plan de refuerzo: por grupo, la meta, las actividades
/// y una lista para marcar la asistencia a cuatro sesiones y quién lo logró.
Future<Uint8List> pdfRefuerzo({
  required List<GrupoPdf> grupos,
  required String curso,
  required String colegio,
  required String periodo,
  required String docente,
  FirmaDocente firma = const FirmaDocente(),
  DateTime? hoy,
}) async {
  Future<pw.Font> fuente(String f) async =>
      pw.Font.ttf(await rootBundle.load('assets/fonts/Outfit-$f.ttf'));
  final normal = await fuente('Regular');
  final media = await fuente('Medium');
  final negrita = await fuente('SemiBold');
  final fuerte = await fuente('Bold');
  final fecha = DateFormat(
    "d 'de' MMMM 'de' yyyy",
    'es_PE',
  ).format(hoy ?? DateTime.now());
  final personas = {
    for (final g in grupos)
      for (final e in g.estudiantes) e.estudiante.id,
  }.length;
  final doc = pw.Document(
    title: 'Plan de refuerzo',
    author: docente,
    creator: 'Kipu Docente',
    theme: pw.ThemeData.withFont(base: normal, bold: negrita),
  );

  pw.Widget texto(
    String s, {
    double size = 9,
    pw.Font? font,
    PdfColor? color,
  }) => pw.Text(
    s,
    style: pw.TextStyle(
      font: font ?? normal,
      fontSize: size,
      color: color ?? _pdf(_tinta),
      lineSpacing: 1.5,
    ),
  );

  pw.Widget casilla() => pw.Container(
    width: 10,
    height: 10,
    decoration: pw.BoxDecoration(
      border: pw.Border.all(color: _suave(_tinta, .55), width: .8),
      borderRadius: pw.BorderRadius.circular(2.5),
    ),
  );

  pw.Widget cabeza(GrupoPdf g) => pw.Container(
    padding: const pw.EdgeInsets.all(12),
    decoration: pw.BoxDecoration(
      color: _suave(g.color, .9),
      borderRadius: pw.BorderRadius.circular(10),
    ),
    child: pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.Row(
          children: [
            pw.Container(
              padding: const pw.EdgeInsets.symmetric(
                horizontal: 8,
                vertical: 4,
              ),
              decoration: pw.BoxDecoration(
                color: _pdf(g.color),
                borderRadius: pw.BorderRadius.circular(7),
              ),
              child: texto(
                g.codigo,
                size: 10,
                font: fuerte,
                color: PdfColors.white,
              ),
            ),
            pw.SizedBox(width: 8),
            pw.Expanded(child: texto(g.titulo, size: 12, font: negrita)),
          ],
        ),
        if (g.meta.isNotEmpty) ...[
          pw.SizedBox(height: 8),
          texto('Meta', size: 8, font: negrita, color: _pdf(_gris)),
          pw.SizedBox(height: 2),
          texto(g.meta, size: 9.5),
        ],
        if (g.actividades.isNotEmpty) ...[
          pw.SizedBox(height: 8),
          texto('Actividades', size: 8, font: negrita, color: _pdf(_gris)),
          for (final a in g.actividades)
            pw.Padding(
              padding: const pw.EdgeInsets.only(top: 4),
              child: pw.Row(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  casilla(),
                  pw.SizedBox(width: 6),
                  pw.Expanded(child: texto(a, size: 9.5)),
                ],
              ),
            ),
        ],
        pw.SizedBox(height: 8),
        pw.Row(
          children: [
            texto('Cuándo: ', size: 9, font: negrita, color: _pdf(_gris)),
            // Sin fecha, queda la línea para escribirla a mano.
            if (g.cuando.isEmpty)
              pw.Container(width: 220, height: .7, color: _pdf(_gris))
            else
              pw.Expanded(child: texto(g.cuando, size: 9.5)),
          ],
        ),
      ],
    ),
  );

  pw.Widget tabla(GrupoPdf g) {
    pw.Widget celda(pw.Widget w, {bool centro = true}) => pw.Container(
      padding: const pw.EdgeInsets.symmetric(horizontal: 5, vertical: 5),
      alignment: centro ? pw.Alignment.center : pw.Alignment.centerLeft,
      child: w,
    );
    pw.Widget cab(String s, {bool centro = true}) => celda(
      texto(s, size: 7.5, font: negrita, color: _pdf(_gris)),
      centro: centro,
    );
    return pw.Table(
      columnWidths: const {
        0: pw.FixedColumnWidth(24),
        1: pw.FlexColumnWidth(),
        2: pw.FixedColumnWidth(38),
        3: pw.FixedColumnWidth(44),
        4: pw.FixedColumnWidth(44),
        5: pw.FixedColumnWidth(44),
        6: pw.FixedColumnWidth(44),
        7: pw.FixedColumnWidth(52),
      },
      defaultVerticalAlignment: pw.TableCellVerticalAlignment.middle,
      border: pw.TableBorder(
        horizontalInside: pw.BorderSide(color: _suave(_tinta, .88)),
        bottom: pw.BorderSide(color: _suave(_tinta, .88)),
      ),
      children: [
        pw.TableRow(
          repeat: true,
          children: [
            cab('N.°'),
            cab('Estudiante', centro: false),
            cab('Nivel'),
            for (var i = 1; i <= 4; i++) cab('Sesión $i'),
            cab('Lo logró'),
          ],
        ),
        for (final (i, e) in g.estudiantes.indexed)
          pw.TableRow(
            children: [
              celda(texto('${i + 1}', size: 8, color: _pdf(_gris))),
              celda(
                texto(
                  '${tituloNombre(e.estudiante.apellidos)}, '
                  '${tituloNombre(e.estudiante.nombres)}',
                  font: media,
                ),
                centro: false,
              ),
              celda(
                texto(
                  e.valor,
                  font: fuerte,
                  color: _pdf(e.inicio ? _rojo : _ambar),
                ),
              ),
              for (var s = 0; s < 5; s++) celda(casilla()),
            ],
          ),
      ],
    );
  }

  doc.addPage(
    pw.MultiPage(
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.fromLTRB(32, 30, 32, 30),
      footer: (ctx) => pw.Row(
        children: [
          texto('Kipu Docente · $fecha', size: 7.5, color: _pdf(_gris)),
          pw.Spacer(),
          texto(
            'Página ${ctx.pageNumber} de ${ctx.pagesCount}',
            size: 7.5,
            color: _pdf(_gris),
          ),
        ],
      ),
      build: (ctx) => [
        pw.Container(
          padding: const pw.EdgeInsets.fromLTRB(18, 14, 18, 14),
          decoration: pw.BoxDecoration(
            color: _pdf(_naranja),
            borderRadius: pw.BorderRadius.circular(12),
          ),
          child: pw.Row(
            children: [
              pw.Expanded(
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    texto(
                      'Plan de refuerzo',
                      size: 18,
                      font: fuerte,
                      color: PdfColors.white,
                    ),
                    pw.SizedBox(height: 3),
                    texto(
                      '$curso · $periodo',
                      size: 10.5,
                      font: media,
                      color: PdfColors.white,
                    ),
                    texto(colegio, size: 9, color: PdfColors.white),
                  ],
                ),
              ),
              pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.end,
                children: [
                  texto(
                    '$personas',
                    size: 22,
                    font: fuerte,
                    color: PdfColors.white,
                  ),
                  texto(
                    personas == 1 ? 'estudiante' : 'estudiantes',
                    size: 8.5,
                    color: PdfColors.white,
                  ),
                ],
              ),
            ],
          ),
        ),
        for (final g in grupos) ...[
          // El grupo no empieza al pie de una hoja.
          pw.NewPage(freeSpace: 210),
          pw.SizedBox(height: 16),
          cabeza(g),
          pw.SizedBox(height: 6),
          tabla(g),
        ],
        pw.SizedBox(height: 10),
        pw.Align(
          alignment: pw.Alignment.centerRight,
          child: firmaPdf(firma, docente, fuente: media, altoImagen: 30),
        ),
      ],
    ),
  );
  return doc.save();
}
