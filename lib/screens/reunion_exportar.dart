import 'package:flutter/material.dart' show Color, Colors;
import 'package:flutter/services.dart' show Uint8List, rootBundle;
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../data/avisos.dart' show horaBonita;
import '../data/cuenta.dart' show FirmaDocente;
import '../data/firma_exportar.dart';

const _tinta = Color(0xFF1F1B2E);
const _gris = Color(0xFF6E6A80);
const _rosa = Color(0xFFD6337F);

PdfColor _pdf(Color c) => PdfColor(c.r, c.g, c.b);
PdfColor _suave(Color c, double t) => _pdf(Color.lerp(c, Colors.white, t)!);

/// Lo que va en la citación y en el acta.
class ReunionPdf {
  final String colegio, ugel, curso, grado, estudiante, apoderado;
  final DateTime fecha;
  final String? hora;
  final String lugar, motivo, conversado;
  final List<String> acuerdos;
  final DateTime? seguimiento;
  final bool vino;
  final String docente;
  final FirmaDocente firma;
  const ReunionPdf({
    required this.colegio,
    this.ugel = '',
    required this.curso,
    required this.grado,
    required this.estudiante,
    this.apoderado = '',
    required this.fecha,
    this.hora,
    this.lugar = '',
    required this.motivo,
    this.conversado = '',
    this.acuerdos = const [],
    this.seguimiento,
    this.vino = true,
    required this.docente,
    this.firma = const FirmaDocente(),
  });
}

/// Fuentes y piezas comunes de las dos hojas.
class _Hoja {
  final pw.Font normal, media, negrita, fuerte;
  _Hoja(this.normal, this.media, this.negrita, this.fuerte);

  static Future<_Hoja> cargar() async {
    Future<pw.Font> f(String n) async =>
        pw.Font.ttf(await rootBundle.load('assets/fonts/Outfit-$n.ttf'));
    return _Hoja(
      await f('Regular'),
      await f('Medium'),
      await f('SemiBold'),
      await f('Bold'),
    );
  }

  pw.Document documento(String titulo, String docente) => pw.Document(
    title: titulo,
    author: docente,
    creator: 'Kipu Docente',
    theme: pw.ThemeData.withFont(base: normal, bold: negrita),
  );

  pw.Widget texto(
    String s, {
    double size = 10.5,
    pw.Font? font,
    PdfColor? color,
    pw.TextAlign? align,
  }) => pw.Text(
    s,
    textAlign: align,
    style: pw.TextStyle(
      font: font ?? normal,
      fontSize: size,
      color: color ?? _pdf(_tinta),
      lineSpacing: 2.5,
    ),
  );

  pw.Widget cabecera(String titulo, ReunionPdf r) => pw.Container(
    width: double.infinity,
    padding: const pw.EdgeInsets.fromLTRB(18, 13, 18, 13),
    decoration: pw.BoxDecoration(
      color: _pdf(_rosa),
      borderRadius: pw.BorderRadius.circular(12),
    ),
    child: pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        texto(titulo, size: 17, font: fuerte, color: PdfColors.white),
        pw.SizedBox(height: 2),
        texto(
          [
            r.colegio,
            if (r.ugel.isNotEmpty)
              r.ugel.toUpperCase().startsWith('UGEL')
                  ? r.ugel
                  : 'UGEL ${r.ugel}',
          ].join(' · '),
          size: 10,
          font: media,
          color: PdfColors.white,
        ),
      ],
    ),
  );

  pw.Widget datos(List<(String, String)> l) => pw.Container(
    width: double.infinity,
    padding: const pw.EdgeInsets.fromLTRB(14, 8, 14, 8),
    decoration: pw.BoxDecoration(
      color: _suave(_rosa, .93),
      borderRadius: pw.BorderRadius.circular(10),
    ),
    child: pw.Column(
      children: [
        for (final (k, v) in l)
          pw.Padding(
            padding: const pw.EdgeInsets.symmetric(vertical: 3.5),
            child: pw.Row(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.SizedBox(
                  width: 84,
                  child: texto(k, size: 9.5, font: negrita, color: _pdf(_gris)),
                ),
                pw.Expanded(child: texto(v, font: media)),
              ],
            ),
          ),
      ],
    ),
  );

  /// Renglones para llenar a mano.
  pw.Widget renglones(int n) => pw.Column(
    children: [
      for (var i = 0; i < n; i++)
        pw.Container(
          height: 21,
          decoration: pw.BoxDecoration(
            border: pw.Border(
              bottom: pw.BorderSide(color: _suave(_tinta, .7), width: .6),
            ),
          ),
        ),
    ],
  );

  /// Línea de firma de la familia, con espacio para su DNI.
  pw.Widget firmaFamilia(String nombre) => pw.SizedBox(
    width: 190,
    child: pw.Column(
      children: [
        pw.SizedBox(height: 40),
        pw.Container(
          height: .7,
          color: _pdf(_tinta),
          margin: const pw.EdgeInsets.symmetric(horizontal: 16),
        ),
        pw.SizedBox(height: 4),
        texto(
          nombre.isEmpty ? 'Madre, padre o apoderado' : nombre,
          size: 8.5,
          font: media,
          align: pw.TextAlign.center,
        ),
        texto('DNI: ____________________', size: 8, color: _pdf(_gris)),
      ],
    ),
  );
}

String _dia(DateTime d) {
  final t = DateFormat("EEEE d 'de' MMMM 'de' yyyy", 'es_PE').format(d);
  return t[0].toUpperCase() + t.substring(1);
}

/// Citación en una hoja, con una parte para cortar que la familia devuelve
/// firmada.
Future<Uint8List> pdfCitacion(ReunionPdf r, {DateTime? hoy}) async {
  final h = await _Hoja.cargar();
  final doc = h.documento('Citación', r.docente);
  final emitida = DateFormat(
    "d 'de' MMMM 'de' yyyy",
    'es_PE',
  ).format(hoy ?? DateTime.now());
  doc.addPage(
    pw.MultiPage(
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.fromLTRB(40, 34, 40, 34),
      build: (_) => [
        h.cabecera('Citación a la familia', r),
        pw.SizedBox(height: 14),
        pw.Align(
          alignment: pw.Alignment.centerRight,
          child: h.texto(emitida, size: 9.5, color: _pdf(_gris)),
        ),
        pw.SizedBox(height: 4),
        h.texto(
          r.apoderado.isEmpty
              ? 'Estimada familia:'
              : 'Estimado(a) ${r.apoderado}:',
          size: 11.5,
          font: h.negrita,
        ),
        pw.SizedBox(height: 7),
        h.texto(
          'Le saludo cordialmente y le invito a una reunión para conversar '
          'sobre ${r.estudiante}, de ${r.grado}.',
        ),
        pw.SizedBox(height: 12),
        h.datos([
          ('Día', _dia(r.fecha)),
          ('Hora', r.hora == null ? 'Por confirmar' : horaBonita(r.hora!)),
          if (r.lugar.isNotEmpty) ('Lugar', r.lugar),
          ('Curso', r.curso),
          ('Motivo', r.motivo),
        ]),
        pw.SizedBox(height: 12),
        h.texto(
          'Su presencia es muy importante para apoyar juntos su aprendizaje. '
          'Si no puede asistir, avíseme para buscar otra fecha.',
        ),
        pw.SizedBox(height: 14),
        pw.Center(child: firmaPdf(r.firma, r.docente, fuente: h.media)),
        pw.SizedBox(height: 22),
        pw.Row(
          children: [
            pw.Expanded(
              child: pw.Divider(
                color: _pdf(_gris),
                thickness: .7,
                borderStyle: pw.BorderStyle.dashed,
              ),
            ),
            pw.Padding(
              padding: const pw.EdgeInsets.symmetric(horizontal: 8),
              child: h.texto(
                'Corte aquí y devuelva esta parte firmada',
                size: 8,
                color: _pdf(_gris),
              ),
            ),
            pw.Expanded(
              child: pw.Divider(
                color: _pdf(_gris),
                thickness: .7,
                borderStyle: pw.BorderStyle.dashed,
              ),
            ),
          ],
        ),
        pw.SizedBox(height: 12),
        // La parte para devolver no se corta entre dos hojas.
        pw.Inseparable(
          child: pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              h.texto('Recibí la citación', size: 12.5, font: h.negrita),
              pw.SizedBox(height: 6),
              h.texto(
                'Estudiante: ${r.estudiante} · ${r.grado}\n'
                'Reunión: ${_dia(r.fecha)}'
                '${r.hora == null ? '' : ', ${horaBonita(r.hora!)}'}',
              ),
              pw.SizedBox(height: 10),
              pw.Row(
                crossAxisAlignment: pw.CrossAxisAlignment.end,
                children: [
                  pw.Expanded(
                    child: pw.Column(
                      crossAxisAlignment: pw.CrossAxisAlignment.start,
                      children: [
                        for (final t in const [
                          'Sí asistiré',
                          'No puedo ese día. Propongo: ______________',
                        ])
                          pw.Padding(
                            padding: const pw.EdgeInsets.only(bottom: 7),
                            child: pw.Row(
                              children: [
                                pw.Container(
                                  width: 11,
                                  height: 11,
                                  decoration: pw.BoxDecoration(
                                    border: pw.Border.all(
                                      color: _pdf(_gris),
                                      width: .8,
                                    ),
                                    borderRadius: pw.BorderRadius.circular(2.5),
                                  ),
                                ),
                                pw.SizedBox(width: 7),
                                h.texto(t, size: 10),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ),
                  h.firmaFamilia(r.apoderado),
                ],
              ),
            ],
          ),
        ),
      ],
    ),
  );
  return doc.save();
}

/// Acta de la reunión o, si la familia no vino, constancia de la citación.
/// Lo que está vacío sale con renglones para llenarlo a mano.
Future<Uint8List> pdfActa(ReunionPdf r) async {
  final h = await _Hoja.cargar();
  final titulo = r.vino
      ? 'Acta de reunión con la familia'
      : 'Constancia de inasistencia a reunión';
  final doc = h.documento(titulo, r.docente);

  // Sin una sola columna: así los textos largos siguen en otra hoja.
  List<pw.Widget> parte(String t, String texto, {int renglones = 3}) => [
    pw.SizedBox(height: 14),
    h.texto(t, size: 11.5, font: h.negrita, color: _pdf(_rosa)),
    pw.SizedBox(height: 4),
    if (texto.isEmpty)
      h.renglones(renglones)
    else
      for (final l in texto.split('\n'))
        if (l.trim().isNotEmpty)
          pw.Padding(
            padding: const pw.EdgeInsets.only(bottom: 3),
            child: h.texto(l),
          ),
  ];

  doc.addPage(
    pw.MultiPage(
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.fromLTRB(40, 34, 40, 34),
      footer: (c) => pw.Align(
        alignment: pw.Alignment.centerRight,
        child: h.texto(
          'Página ${c.pageNumber} de ${c.pagesCount}',
          size: 7.5,
          color: _pdf(_gris),
        ),
      ),
      build: (_) => [
        h.cabecera(titulo, r),
        pw.SizedBox(height: 12),
        h.datos([
          ('Estudiante', r.estudiante),
          ('Grado', r.grado),
          ('Curso', r.curso),
          (
            r.vino ? 'Con quién' : 'Citado(a)',
            r.apoderado.isEmpty ? '________________________' : r.apoderado,
          ),
          (
            'Fecha',
            [_dia(r.fecha), if (r.hora != null) horaBonita(r.hora!)].join(', '),
          ),
          if (r.lugar.isNotEmpty) ('Lugar', r.lugar),
        ]),
        ...parte('Motivo', r.motivo),
        if (r.vino) ...[
          ...parte('Lo conversado', r.conversado, renglones: 4),
          ...parte(
            'Acuerdos',
            [for (final (i, a) in r.acuerdos.indexed) '${i + 1}. $a']
                .join('\n'),
            renglones: 4,
          ),
          if (r.seguimiento != null)
            ...parte(
              'Seguimiento',
              'Volveremos a conversar el '
                  '${_dia(r.seguimiento!).toLowerCase()}.',
            ),
        ] else ...[
          pw.SizedBox(height: 14),
          h.texto(
            'La familia fue citada en la fecha indicada y no asistió a la '
            'reunión. Se deja constancia para coordinar una nueva fecha.',
          ),
          ...parte('Observaciones', ''),
        ],
        pw.SizedBox(height: 26),
        pw.Inseparable(
          child: pw.Row(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            mainAxisAlignment: r.vino
                ? pw.MainAxisAlignment.spaceAround
                : pw.MainAxisAlignment.end,
            children: [
              if (r.vino) h.firmaFamilia(r.apoderado),
              firmaPdf(r.firma, r.docente, fuente: h.media),
            ],
          ),
        ),
      ],
    ),
  );
  return doc.save();
}
