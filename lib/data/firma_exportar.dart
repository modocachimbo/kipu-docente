import 'package:excel/excel.dart' as xl;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import 'cuenta.dart' show FirmaDocente;

/// Bloque de firma del docente para cualquier PDF: imagen de la firma, línea,
/// nombre con título («Lic. Lucía Ramos»), cargo y DNI, tal como se puso en
/// Mi perfil › Pie de firma.
pw.Widget firmaPdf(
  FirmaDocente firma,
  String docente, {
  String rol = 'Docente',
  pw.Font? fuente,
  PdfColor tinta = const PdfColor.fromInt(0xFF1E1B2E),
  PdfColor gris = const PdfColor.fromInt(0xFF6B6880),
  double ancho = 190,
  double altoImagen = 40,
}) {
  final nombre = firma.pie(docente);
  return pw.SizedBox(
    width: ancho,
    child: pw.Column(
      mainAxisSize: pw.MainAxisSize.min,
      children: [
        pw.SizedBox(
          height: altoImagen,
          child: firma.imagen != null
              ? pw.Image(pw.MemoryImage(firma.imagen!), fit: pw.BoxFit.contain)
              : null,
        ),
        pw.Container(
          height: .7,
          color: tinta,
          margin: const pw.EdgeInsets.symmetric(horizontal: 16),
        ),
        pw.SizedBox(height: 4),
        pw.Text(
          nombre.isEmpty ? 'Firma del docente' : nombre,
          textAlign: pw.TextAlign.center,
          style: pw.TextStyle(fontSize: 8.5, font: fuente, color: tinta),
        ),
        pw.Text(
          firma.rol(rol),
          textAlign: pw.TextAlign.center,
          style: pw.TextStyle(fontSize: 7.5, color: gris),
        ),
        if (firma.dni.isNotEmpty)
          pw.Text(
            'DNI ${firma.dni}',
            textAlign: pw.TextAlign.center,
            style: pw.TextStyle(fontSize: 7.5, color: gris),
          ),
      ],
    ),
  );
}

/// Pie de firma al final de una hoja de Excel (Excel no guarda la imagen de
/// la firma, así que va la línea para firmar a mano). Escribe desde [fila]
/// y devuelve la fila siguiente.
int firmaExcel(
  xl.Sheet hoja,
  int fila,
  FirmaDocente firma,
  String docente, {
  String rol = 'Docente',
  int columna = 0,
}) {
  final nombre = firma.pie(docente);
  final lineas = [
    '______________________________',
    if (nombre.isNotEmpty) nombre,
    firma.rol(rol),
    if (firma.dni.isNotEmpty) 'DNI ${firma.dni}',
  ];
  var f = fila + 1;
  for (final (i, l) in lineas.indexed) {
    hoja.updateCell(
      xl.CellIndex.indexByColumnRow(columnIndex: columna, rowIndex: f++),
      xl.TextCellValue(l),
      cellStyle: xl.CellStyle(
        fontFamily: 'Calibri',
        fontSize: i == 1 ? 11 : 10,
        bold: i == 1,
        fontColorHex: xl.ExcelColor.fromHexString(
          i <= 1 ? 'FF1E1B2E' : 'FF6B6880',
        ),
      ),
    );
  }
  return f;
}

/// «Docente: Lic. Lucía Ramos · DNI 12345678» para los encabezados.
String lineaDocente(FirmaDocente firma, String docente) {
  final nombre = firma.pie(docente);
  return [
    if (nombre.isNotEmpty) 'Docente: $nombre',
    if (firma.dni.isNotEmpty) 'DNI ${firma.dni}',
  ].join(' · ');
}
