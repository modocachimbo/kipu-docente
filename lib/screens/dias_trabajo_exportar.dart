import 'package:flutter/services.dart' show Uint8List, rootBundle;
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../data/cuenta.dart' show FirmaDocente;
import '../data/dias_trabajo.dart';
import '../data/firma_exportar.dart';

const _tinta = PdfColor.fromInt(0xFF1F1B2E);
const _gris = PdfColor.fromInt(0xFF6E6A80);
const _tono = PdfColor.fromInt(0xFF0E9AA7);
const _linea = PdfColor.fromInt(0xFFE4E3EC);

String _dia(String fecha) =>
    DateFormat("EEEE d 'de' MMMM", 'es_PE').format(DateTime.parse(fecha));

/// Los días trabajados de un mes en un colegio, para presentar o cobrar.
Future<Uint8List> pdfDiasTrabajo({
  required String colegio,
  required DateTime mes,
  required List<DiaTrabajo> dias,
  required String docente,
  FirmaDocente firma = const FirmaDocente(),
}) async {
  Future<pw.Font> fuente(String f) async =>
      pw.Font.ttf(await rootBundle.load('assets/fonts/Outfit-$f.ttf'));
  final normal = await fuente('Regular');
  final negrita = await fuente('SemiBold');
  final doc = pw.Document(
    title: 'Días trabajados',
    author: docente,
    creator: 'Kipu Docente',
    theme: pw.ThemeData.withFont(base: normal, bold: negrita),
  );
  final l = [
    for (final d in dias)
      if (d.trabajado) d,
  ];
  final ausencias = [
    for (final d in dias)
      if (d.ausencia) d,
  ];
  final minutos = l.fold(0, (s, d) => s + d.minutos);
  final conHoras = minutos > 0;
  final conNotas = l.any((d) => d.marca.nota.isNotEmpty);

  pw.Widget celda(String s, {bool cab = false, bool centro = false}) =>
      pw.Container(
        alignment: centro ? pw.Alignment.center : pw.Alignment.centerLeft,
        padding: const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 5),
        child: pw.Text(
          s,
          style: pw.TextStyle(
            font: cab ? negrita : normal,
            fontSize: cab ? 8.5 : 9.5,
            color: cab ? _gris : _tinta,
          ),
        ),
      );

  final nombreMes = DateFormat('MMMM yyyy', 'es_PE').format(mes);
  final linea = lineaDocente(firma, docente);
  doc.addPage(
    pw.MultiPage(
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.fromLTRB(40, 36, 40, 32),
      footer: (c) => pw.Text(
        'Kipu Docente · Página ${c.pageNumber} de ${c.pagesCount}',
        style: const pw.TextStyle(fontSize: 7.5, color: _gris),
      ),
      build: (_) => [
        pw.Text(
          'Días trabajados',
          style: pw.TextStyle(font: negrita, fontSize: 20, color: _tono),
        ),
        pw.SizedBox(height: 4),
        pw.Text(
          '$colegio · ${nombreMes[0].toUpperCase()}${nombreMes.substring(1)}',
          style: pw.TextStyle(font: negrita, fontSize: 12, color: _tinta),
        ),
        if (linea.isNotEmpty)
          pw.Text(
            linea,
            style: const pw.TextStyle(fontSize: 9.5, color: _gris),
          ),
        pw.SizedBox(height: 14),
        pw.Table(
          columnWidths: {
            0: const pw.FixedColumnWidth(34),
            1: const pw.FlexColumnWidth(3),
            if (conHoras) 2: const pw.FlexColumnWidth(1.4),
            if (conNotas) conHoras ? 3 : 2: const pw.FlexColumnWidth(3),
          },
          border: const pw.TableBorder(
            horizontalInside: pw.BorderSide(color: _linea, width: .7),
            bottom: pw.BorderSide(color: _linea, width: .7),
          ),
          children: [
            pw.TableRow(
              decoration: const pw.BoxDecoration(
                color: PdfColor.fromInt(0xFFE7F5F6),
              ),
              children: [
                celda('N.°', cab: true, centro: true),
                celda('Día', cab: true),
                if (conHoras) celda('Horas', cab: true),
                if (conNotas) celda('Nota', cab: true),
              ],
            ),
            for (final (i, d) in l.indexed)
              pw.TableRow(
                children: [
                  celda('${i + 1}', centro: true),
                  celda(_dia(d.fecha)),
                  if (conHoras)
                    celda(d.minutos == 0 ? '-' : textoMinutos(d.minutos)),
                  if (conNotas) celda(d.marca.nota),
                ],
              ),
          ],
        ),
        pw.SizedBox(height: 12),
        pw.Text(
          [
            'Total: ${l.length} ${l.length == 1 ? 'día' : 'días'}',
            if (conHoras) textoMinutos(minutos),
          ].join(' · '),
          style: pw.TextStyle(font: negrita, fontSize: 13, color: _tinta),
        ),
        if (ausencias.isNotEmpty) ...[
          pw.SizedBox(height: 16),
          pw.Text(
            'Días no trabajados',
            style: pw.TextStyle(font: negrita, fontSize: 11, color: _tinta),
          ),
          for (final d in ausencias)
            pw.Padding(
              padding: const pw.EdgeInsets.only(top: 4),
              child: pw.Text(
                '${_dia(d.fecha)}: ${d.textoMotivo}',
                style: const pw.TextStyle(fontSize: 9.5, color: _tinta),
              ),
            ),
        ],
        pw.SizedBox(height: 40),
        pw.Align(
          alignment: pw.Alignment.centerRight,
          child: firmaPdf(firma, docente, fuente: negrita),
        ),
      ],
    ),
  );
  return doc.save();
}
