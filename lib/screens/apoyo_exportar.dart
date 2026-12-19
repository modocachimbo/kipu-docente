import 'package:flutter/material.dart' show Color, Colors;
import 'package:flutter/services.dart' show Uint8List, rootBundle;
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../data/cuenta.dart' show FirmaDocente;
import '../data/registro.dart' show tituloNombre;
import '../data/reportes.dart';

const _tinta = Color(0xFF1F1B2E);
const _gris = Color(0xFF6E6A80);
const _rojo = Color(0xFFE5484D);
const _naranja = Color(0xFFF08A24);
const _ambar = Color(0xFFE0A31F);

PdfColor _pdf(Color c) => PdfColor(c.r, c.g, c.b);
PdfColor _suave(Color c, double t) => _pdf(Color.lerp(c, Colors.white, t)!);

/// Cuándo un estudiante sale en «Necesitan apoyo» (lo mismo que Reportes).
const criteriosApoyo = [
  'Promedio desaprobado (menos de 10.5, o C en letras).',
  'Bajó 2 puntos o más respecto al periodo anterior.',
  '30 % o más de faltas (con al menos 4 clases registradas).',
  '3 o más conductas por mejorar (y más que las positivas).',
  '2 o más anotaciones negativas en el anecdotario.',
];

/// Prioridad según el peso de los motivos.
(String, Color) prioridadApoyo(int peso) => peso >= 4
    ? ('Alta', _rojo)
    : peso >= 2
    ? ('Media', _naranja)
    : ('Baja', _ambar);

/// PDF con los estudiantes que necesitan apoyo, agrupados por colegio y
/// por grado y sección. [filtro] describe lo elegido («Todos los colegios»).
Future<Uint8List> pdfApoyo({
  required List<Riesgo> lista,
  required String filtro,
  required String docente,
  required int anio,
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
  final doc = pw.Document(
    title: 'Estudiantes que necesitan apoyo',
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
    ),
  );

  // Colegio → «grado sección» → estudiantes.
  final grupos = <String, Map<String, List<Riesgo>>>{};
  for (final r in lista) {
    final c = r.curso.curso;
    (grupos[c.colegio.nombre] ??= {})['${c.curso.grado} ${c.curso.seccion}'] ??=
        [];
    grupos[c.colegio.nombre]!['${c.curso.grado} ${c.curso.seccion}']!.add(r);
  }
  final colegios = grupos.keys.toList()..sort();

  final linea = _suave(_tinta, .9);

  pw.Widget pastilla(String s, Color c) => pw.Container(
    padding: const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 2),
    decoration: pw.BoxDecoration(
      color: _suave(c, .86),
      borderRadius: pw.BorderRadius.circular(8),
    ),
    child: texto(s, size: 7.5, font: negrita, color: _pdf(c)),
  );

  pw.Widget tabla(List<Riesgo> l) {
    l.sort((a, b) {
      final p = b.peso.compareTo(a.peso);
      return p != 0
          ? p
          : a.estudiante.apellidos.compareTo(b.estudiante.apellidos);
    });
    pw.Widget cab(String s, {pw.Alignment a = pw.Alignment.centerLeft}) =>
        pw.Container(
          alignment: a,
          padding: const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 5),
          child: texto(s, size: 7.5, font: negrita, color: _pdf(_gris)),
        );
    return pw.Table(
      columnWidths: const {
        0: pw.FixedColumnWidth(22),
        1: pw.FlexColumnWidth(3),
        2: pw.FlexColumnWidth(2),
        3: pw.FlexColumnWidth(4),
        4: pw.FixedColumnWidth(52),
      },
      border: pw.TableBorder(horizontalInside: pw.BorderSide(color: linea)),
      children: [
        pw.TableRow(
          decoration: pw.BoxDecoration(color: _suave(_tinta, .95)),
          children: [
            cab('N.°', a: pw.Alignment.center),
            cab('Estudiante'),
            cab('Curso'),
            cab('Motivos'),
            cab('Prioridad', a: pw.Alignment.center),
          ],
        ),
        for (var i = 0; i < l.length; i++)
          pw.TableRow(
            verticalAlignment: pw.TableCellVerticalAlignment.middle,
            children: [
              pw.Padding(
                padding: const pw.EdgeInsets.all(6),
                child: pw.Center(
                  child: texto('${i + 1}', size: 8, color: _pdf(_gris)),
                ),
              ),
              pw.Padding(
                padding: const pw.EdgeInsets.all(6),
                child: texto(
                  '${tituloNombre(l[i].estudiante.apellidos)}, '
                  '${tituloNombre(l[i].estudiante.nombres)}',
                  font: media,
                ),
              ),
              pw.Padding(
                padding: const pw.EdgeInsets.all(6),
                child: texto(l[i].curso.curso.curso.nombre, size: 8),
              ),
              pw.Padding(
                padding: const pw.EdgeInsets.all(6),
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    for (final m in l[i].motivos)
                      texto('• $m', size: 8, color: _pdf(_tinta)),
                  ],
                ),
              ),
              pw.Center(
                child: pastilla(
                  prioridadApoyo(l[i].peso).$1,
                  prioridadApoyo(l[i].peso).$2,
                ),
              ),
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
            color: _pdf(_rojo),
            borderRadius: pw.BorderRadius.circular(12),
          ),
          child: pw.Row(
            children: [
              pw.Expanded(
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    texto(
                      'Estudiantes que necesitan apoyo',
                      size: 17,
                      font: fuerte,
                      color: PdfColors.white,
                    ),
                    pw.SizedBox(height: 3),
                    texto(
                      '$filtro · Año $anio',
                      size: 10,
                      font: media,
                      color: PdfColors.white,
                    ),
                  ],
                ),
              ),
              pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.end,
                children: [
                  texto(
                    '${lista.length}',
                    size: 22,
                    font: fuerte,
                    color: PdfColors.white,
                  ),
                  texto(
                    lista.length == 1 ? 'estudiante' : 'estudiantes',
                    size: 8.5,
                    color: PdfColors.white,
                  ),
                ],
              ),
            ],
          ),
        ),
        pw.SizedBox(height: 10),
        pw.Row(
          children: [
            texto('Docente: ', size: 9, color: _pdf(_gris)),
            texto(docente.isEmpty ? '—' : docente, size: 9, font: media),
            pw.Spacer(),
            texto('Generado el $fecha', size: 9, color: _pdf(_gris)),
          ],
        ),
        pw.SizedBox(height: 10),
        pw.Container(
          width: double.infinity,
          padding: const pw.EdgeInsets.fromLTRB(12, 9, 12, 9),
          decoration: pw.BoxDecoration(
            color: _suave(_tinta, .96),
            borderRadius: pw.BorderRadius.circular(10),
          ),
          child: pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              texto(
                'Sale en esta lista quien cumple al menos una condición:',
                size: 8.5,
                font: negrita,
              ),
              pw.SizedBox(height: 3),
              for (final c in criteriosApoyo)
                texto('• $c', size: 8, color: _pdf(_gris)),
            ],
          ),
        ),
        if (lista.isEmpty)
          pw.Padding(
            padding: const pw.EdgeInsets.only(top: 40),
            child: pw.Center(
              child: texto(
                '¡Nadie necesita apoyo especial por ahora!',
                size: 12,
                font: media,
                color: _pdf(_gris),
              ),
            ),
          ),
        for (final col in colegios) ...[
          pw.SizedBox(height: 16),
          texto(col, size: 13, font: fuerte),
          for (final gs in (grupos[col]!.keys.toList()..sort())) ...[
            pw.SizedBox(height: 8),
            pw.Row(
              children: [
                pastilla(gs, _rojo),
                pw.SizedBox(width: 6),
                texto(
                  '${grupos[col]![gs]!.length} '
                  '${grupos[col]![gs]!.length == 1 ? 'estudiante' : 'estudiantes'}',
                  size: 8.5,
                  color: _pdf(_gris),
                ),
              ],
            ),
            pw.SizedBox(height: 5),
            tabla(grupos[col]![gs]!),
          ],
        ],
        pw.SizedBox(height: 36),
        pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.end,
          children: [
            pw.SizedBox(
              width: 180,
              child: pw.Column(
                children: [
                  if (firma.imagen != null)
                    pw.Image(
                      pw.MemoryImage(firma.imagen!),
                      height: 42,
                      fit: pw.BoxFit.contain,
                    )
                  else
                    pw.SizedBox(height: 42),
                  pw.Container(height: .8, color: _pdf(_tinta)),
                  pw.SizedBox(height: 3),
                  texto(
                    firma.pie(docente).isEmpty ? 'Docente' : firma.pie(docente),
                    size: 8.5,
                    font: media,
                  ),
                  texto(firma.rol('Docente'), size: 7.5, color: _pdf(_gris)),
                  if (firma.dni.isNotEmpty)
                    texto('DNI ${firma.dni}', size: 7.5, color: _pdf(_gris)),
                ],
              ),
            ),
          ],
        ),
      ],
    ),
  );
  return doc.save();
}
