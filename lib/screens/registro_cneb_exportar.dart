import 'dart:math' show max, min;

import 'package:excel/excel.dart' as xl;
import 'package:flutter/material.dart' show Color, Colors;
import 'package:flutter/services.dart' show Uint8List, rootBundle;
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../data/cneb.dart';
import '../data/columnas.dart';
import '../data/cuenta.dart' show FirmaDocente;
import '../data/database.dart';
import '../data/firma_exportar.dart';
import '../data/paises.dart';
import '../data/registro_cneb.dart';

/// Un periodo del registro CNEB listo para descargar.
class HojaCneb {
  final String periodo;
  final List<Estudiante> estudiantes;

  /// {competencia: columnas} y {columnaId: {estudianteId: valor}}.
  final Map<String, List<RegistroColumna>> evidencias;
  final Map<int, Map<int, String>> notas;
  final PorCompetencia logros;
  final PorCompetencia conclusiones;
  final Map<int, ConfigColumna> configs;

  const HojaCneb({
    required this.periodo,
    required this.estudiantes,
    required this.evidencias,
    required this.notas,
    required this.logros,
    required this.conclusiones,
    this.configs = const {},
  });

  List<RegistroColumna> cols(Competencia c) => evidencias[c.id] ?? const [];

  /// Capacidades con sus columnas, si se eligió alguna.
  List<(String, List<RegistroColumna>)> caps(Competencia c) => [
    for (final (n, l) in porCapacidad(c.id, cols(c), configs))
      (n.isEmpty ? 'Varias capacidades' : n, l),
  ];

  bool get conCapacidades => evidencias.values.any(
    (l) => l.any((c) => (configs[c.id]?.capacidad ?? '').isNotEmpty),
  );

  /// Lo que va bajo el código: el criterio o, si no hay, el tema.
  String detalle(RegistroColumna c) {
    final criterio = configs[c.id]?.criterio ?? '';
    return criterio.isNotEmpty ? criterio : c.tema ?? '';
  }

  List<int> conteo(Competencia c, Escala e) =>
      contarNiveles([for (final x in estudiantes) logros[c.id]?[x.id]], e);
}

class ReporteCneb {
  final String colegio;
  final Curso curso;
  final String docente;
  final FirmaDocente firma;
  final String alcance;
  final DatosOficiales oficiales;
  final List<Competencia> competencias;
  final Map<String, Color> tonos;

  /// C1, C2… iguales a los de la pantalla aunque no salgan todas.
  final Map<String, String>? codigosPropios;
  Map<String, String> get codigos =>
      codigosPropios ?? codigosCompetencias(competencias);

  /// Escala del nivel de logro.
  final Escala escala;
  final Escala? Function(RegistroColumna) escalaDe;
  final List<HojaCneb> hojas;

  /// El registro lleva conclusiones: se avisa a quién le falta.
  final bool pideConclusiones;

  /// También salen si hay alguna escrita, aunque la columna esté oculta.
  bool get conConclusiones =>
      pideConclusiones ||
      hojas.any(
        (h) => h.conclusiones.values.any((m) => m.values.any((t) => t != '')),
      );

  const ReporteCneb({
    required this.colegio,
    required this.curso,
    required this.docente,
    required this.alcance,
    required this.competencias,
    required this.tonos,
    this.codigosPropios,
    required this.escala,
    required this.escalaDe,
    required this.hojas,
    this.pideConclusiones = true,
    this.firma = const FirmaDocente(),
    this.oficiales = const DatosOficiales(),
  });

  String get titulo =>
      'Registro auxiliar ${curso.nombre} ${curso.grado} ${curso.seccion}';

  /// Encabezado: área, curso, ciclo, periodo y docente.
  String linea(String periodo) => [
    'Área: ${curso.area ?? curso.nombre}',
    if (curso.area != null && curso.area != curso.nombre) curso.nombre,
    '${curso.grado} ${curso.seccion} · ${curso.nivel}'
        '${cicloEbr(curso).isEmpty ? '' : ' · Ciclo ${cicloEbr(curso)}'}',
    periodo,
    if (lineaDocente(firma, docente).isNotEmpty) lineaDocente(firma, docente),
  ].join('   |   ');

  /// Todos los estudiantes que salen en algún periodo.
  List<Estudiante> get todos {
    final vistos = <int>{};
    return [
      for (final h in hojas)
        for (final e in h.estudiantes)
          if (vistos.add(e.id)) e,
    ]..sort((a, b) => _nombre(a).compareTo(_nombre(b)));
  }

  String get archivo =>
      'registro-cneb-${curso.nombre}-${curso.grado}${curso.seccion}-$alcance'
          .toLowerCase()
          .replaceAll(RegExp(r'[^a-z0-9áéíóúñ]+'), '-');
}

const _tinta = Color(0xFF1F1B2E);
const _gris = Color(0xFF6E6A80);
const _rojo = Color(0xFFC2334A);

String _nombre(Estudiante e) => '${e.apellidos.toUpperCase()}, ${e.nombres}';

String _ver(String? v) {
  if (v == null) return '';
  final n = double.tryParse(v.replaceAll(',', '.'));
  if (n == null) return v;
  return n == n.roundToDouble() ? '${n.round()}' : '$n'.replaceAll('.', ',');
}

/// Logrado / No logrado se acorta para que entre en la celda.
String _corta(String? v, Escala? e) {
  if (v != null && e != null && !e.numerica && e.valores.length == 2) {
    return v == e.valores.first.codigo ? 'Sí' : 'No';
  }
  return _ver(v);
}

/// Grupos de competencias que caben en una hoja: ninguna se parte en dos.
List<List<Competencia>> bloquesCneb(
  List<Competencia> comps,
  int Function(Competencia) columnas, {
  int maximo = 18,
}) {
  final r = <List<Competencia>>[];
  var usadas = 0;
  for (final c in comps) {
    // Cada competencia ocupa al menos dos columnas para que se lea su nombre.
    final n = max(2, columnas(c) + 1);
    if (r.isEmpty || usadas + n > maximo) {
      r.add([]);
      usadas = 0;
    }
    r.last.add(c);
    usadas += n;
  }
  return r;
}

Future<Uint8List> pdfRegistroCneb(ReporteCneb r) async {
  Future<pw.Font> fuente(String f) async =>
      pw.Font.ttf(await rootBundle.load('assets/fonts/Outfit-$f.ttf'));
  final normal = await fuente('Regular');
  final negrita = await fuente('SemiBold');
  final fuerte = await fuente('Bold');
  PdfColor pdf(Color c) => PdfColor(c.r, c.g, c.b);
  PdfColor suave(Color c, double t) => pdf(Color.lerp(c, Colors.white, t)!);
  final codigos = r.codigos;
  final doc = pw.Document(
    title: r.titulo,
    author: r.docente,
    creator: 'Kipu Docente',
    theme: pw.ThemeData.withFont(base: normal, bold: negrita),
  );
  final hoy = DateFormat(
    "d 'de' MMMM 'de' yyyy",
    'es_PE',
  ).format(DateTime.now());
  final linea = suave(_tinta, .88);

  pw.Widget texto(
    String s, {
    double size = 8,
    pw.Font? font,
    PdfColor? color,
    pw.TextAlign? align,
    int? maxLines,
  }) => pw.Text(
    s,
    textAlign: align,
    maxLines: maxLines,
    overflow: maxLines == null ? null : pw.TextOverflow.clip,
    style: pw.TextStyle(
      font: font,
      fontSize: size,
      color: color ?? pdf(_tinta),
    ),
  );

  pw.Widget nivel(String? v, double size) {
    if (v == null) return texto('·', size: size, color: suave(_gris, .5));
    final i = indiceNivel(v, r.escala);
    final c = i < 0 ? _gris : Color(r.escala.valores[i].color);
    return pw.Container(
      padding: const pw.EdgeInsets.symmetric(horizontal: 5, vertical: 1),
      decoration: pw.BoxDecoration(
        color: i == 0 ? pdf(c) : suave(c, .84),
        borderRadius: pw.BorderRadius.circular(3.5),
      ),
      child: texto(
        _ver(v),
        size: size,
        font: negrita,
        color: i == 0
            ? pdf(Colors.white)
            : pdf(Color.lerp(c, Colors.black, .15)!),
      ),
    );
  }

  const anchoHoja = 842.0 - 56;
  const wN = 20.0, wNom = 170.0;

  pw.Widget celda(
    pw.Widget? hijo,
    double an,
    double alto, {
    PdfColor? fondo,
    pw.Alignment al = pw.Alignment.center,
    double pad = 2,
  }) => pw.Container(
    width: an,
    height: alto,
    alignment: al,
    padding: pw.EdgeInsets.symmetric(horizontal: pad),
    decoration: pw.BoxDecoration(
      color: fondo,
      border: pw.Border.all(color: linea, width: .4),
    ),
    child: hijo,
  );

  /// Una hoja por grupo de estudiantes: cada una repite la cabecera.
  List<List<Estudiante>> grupos(HojaCneb h, bool primeraHoja) {
    final l = h.estudiantes, r = <List<Estudiante>>[];
    for (var i = 0; i < l.length;) {
      final n = primeraHoja && r.isEmpty ? 29 : 32;
      r.add(l.sublist(i, min(l.length, i + n)));
      i += n;
    }
    return r.isEmpty ? [const []] : r;
  }

  List<pw.Widget> tabla(
    HojaCneb h,
    List<Competencia> comps,
    List<Estudiante> lista,
    int desde,
  ) {
    // Con muchos estudiantes las filas se ajustan para entrar en la hoja.
    final conCap = comps.any(
      (c) => h.cols(c).any((x) => (h.configs[x.id]?.capacidad ?? '') != ''),
    );
    final capH = conCap ? 24.0 : 0.0;
    final fila = ((370 - capH) / max(1, lista.length)).clamp(12.0, 16.0);
    // Las competencias sin evidencias dejan una columna en blanco.
    final n = comps.fold(0, (s, c) => s + max(2, h.cols(c).length + 1));
    final w = ((anchoHoja - wN - wNom) / max(1, n)).clamp(0.0, 74.0);
    final size = w < 32 ? 7.2 : 8.4;
    pw.Widget capacidad(String s, double an, Color tono) => celda(
      texto(s, size: an < 60 ? 4.6 : 5.6, maxLines: an < 60 ? 4 : 3),
      an,
      capH,
      fondo: suave(tono, .82),
      al: pw.Alignment.centerLeft,
      pad: 3,
    );
    final cabeza = pw.Row(
      crossAxisAlignment: pw.CrossAxisAlignment.end,
      children: [
        celda(
          texto('N.°', size: 7, font: negrita),
          wN,
          62 + capH,
          fondo: suave(_tinta, .93),
        ),
        celda(
          texto('APELLIDOS Y NOMBRES', size: 7, font: negrita),
          wNom,
          62 + capH,
          fondo: suave(_tinta, .93),
          al: pw.Alignment.centerLeft,
          pad: 5,
        ),
        for (final c in comps)
          pw.Column(
            children: [
              celda(
                texto(
                  '${codigos[c.id]} · ${c.corto}',
                  size: 7,
                  font: negrita,
                  color: pdf(Colors.white),
                  maxLines: 2,
                ),
                w * max(2, h.cols(c).length + 1),
                22,
                fondo: pdf(r.tonos[c.id]!),
                al: pw.Alignment.centerLeft,
                pad: 5,
              ),
              if (conCap)
                pw.Row(
                  children: [
                    for (final (n, l) in h.caps(c))
                      capacidad(n, w * l.length, r.tonos[c.id]!),
                    capacidad(
                      '',
                      h.cols(c).isEmpty ? w * 2 : w,
                      r.tonos[c.id]!,
                    ),
                  ],
                ),
              pw.Row(
                children: [
                  if (h.cols(c).isEmpty)
                    celda(null, w, 40, fondo: suave(r.tonos[c.id]!, .9)),
                  for (final col in h.cols(c))
                    celda(
                      pw.Column(
                        mainAxisAlignment: pw.MainAxisAlignment.center,
                        children: [
                          texto(
                            col.codigo,
                            size: size,
                            font: fuerte,
                            maxLines: 1,
                          ),
                          if (h.detalle(col).isNotEmpty)
                            texto(
                              h.detalle(col),
                              size: 5.4,
                              color: pdf(_gris),
                              align: pw.TextAlign.center,
                              maxLines: 3,
                            ),
                        ],
                      ),
                      w,
                      40,
                      fondo: suave(r.tonos[c.id]!, .9),
                      pad: 1.5,
                    ),
                  celda(
                    texto(
                      'NIVEL DE LOGRO',
                      size: 6,
                      font: fuerte,
                      align: pw.TextAlign.center,
                    ),
                    w,
                    40,
                    fondo: suave(r.tonos[c.id]!, .72),
                    pad: 1,
                  ),
                ],
              ),
            ],
          ),
      ],
    );
    return [
      cabeza,
      for (final (i, e) in lista.indexed)
        pw.Row(
          children: [
            celda(texto('${desde + i}', size: 7, color: pdf(_gris)), wN, fila),
            celda(
              texto(_nombre(e), size: 7.4, maxLines: 1),
              wNom,
              fila,
              al: pw.Alignment.centerLeft,
              pad: 5,
            ),
            for (final c in comps) ...[
              if (h.cols(c).isEmpty) celda(null, w, fila),
              for (final col in h.cols(c))
                celda(
                  () {
                    final v = h.notas[col.id]?[e.id];
                    final esc = r.escalaDe(col);
                    return texto(
                      _corta(v, esc),
                      size: size,
                      maxLines: 1,
                      color: esc != null && enInicio(v, esc)
                          ? pdf(_rojo)
                          : null,
                    );
                  }(),
                  w,
                  fila,
                ),
              celda(
                nivel(h.logros[c.id]?[e.id], size),
                w,
                fila,
                fondo: suave(r.tonos[c.id]!, .93),
              ),
            ],
          ],
        ),
    ];
  }

  /// Cuántos estudiantes hay en cada nivel, por competencia.
  List<pw.Widget> reparto(HojaCneb h) => [
    texto(
      'Estudiantes por nivel de logro · ${h.periodo}',
      size: 13,
      font: fuerte,
    ),
    pw.SizedBox(height: 7),
    pw.TableHelper.fromTextArray(
      headers: [
        'Competencia',
        for (final v in r.escala.valores) v.codigo,
        'Sin nivel',
      ],
      data: [
        for (final c in r.competencias)
          () {
            final n = h.conteo(c, r.escala);
            final puestos = n.fold(0, (a, b) => a + b);
            return [
              '${codigos[c.id]} · ${c.nombre}',
              for (final x in n)
                x == 0 ? '0' : '$x  (${(x * 100 / puestos).round()} %)',
              '${h.estudiantes.length - puestos}',
            ];
          }(),
      ],
      columnWidths: {
        0: const pw.FlexColumnWidth(),
        for (var i = 1; i <= r.escala.valores.length + 1; i++)
          i: const pw.FixedColumnWidth(66),
      },
      headerStyle: pw.TextStyle(font: negrita, fontSize: 8),
      headerDecoration: pw.BoxDecoration(color: suave(_tinta, .93)),
      cellStyle: const pw.TextStyle(fontSize: 8),
      cellPadding: const pw.EdgeInsets.all(4),
      cellAlignments: {
        for (var i = 1; i <= r.escala.valores.length + 1; i++)
          i: pw.Alignment.center,
      },
      border: pw.TableBorder.all(color: linea, width: .4),
    ),
  ];

  /// Año completo: el nivel de cada competencia, periodo por periodo.
  List<pw.Widget> tablaAnio(List<Estudiante> lista, int desde) {
    final w =
        (anchoHoja - wN - wNom) /
        max(1, r.competencias.length * r.hojas.length);
    final fila = (400 / max(1, lista.length)).clamp(12.0, 16.0);
    return [
      pw.Row(
        children: [
          celda(
            texto('N.°', size: 7, font: negrita),
            wN,
            38,
            fondo: suave(_tinta, .93),
          ),
          celda(
            texto('APELLIDOS Y NOMBRES', size: 7, font: negrita),
            wNom,
            38,
            fondo: suave(_tinta, .93),
            al: pw.Alignment.centerLeft,
            pad: 5,
          ),
          for (final c in r.competencias)
            pw.Column(
              children: [
                celda(
                  texto(
                    '${codigos[c.id]} · ${c.corto}',
                    size: 7,
                    font: negrita,
                    color: pdf(Colors.white),
                    maxLines: 2,
                  ),
                  w * r.hojas.length,
                  22,
                  fondo: pdf(r.tonos[c.id]!),
                  al: pw.Alignment.centerLeft,
                  pad: 5,
                ),
                pw.Row(
                  children: [
                    for (final h in r.hojas)
                      celda(
                        texto(
                          h.periodo.split(' ').first,
                          size: 7.5,
                          font: fuerte,
                        ),
                        w,
                        16,
                        fondo: suave(r.tonos[c.id]!, .82),
                      ),
                  ],
                ),
              ],
            ),
        ],
      ),
      for (final (i, e) in lista.indexed)
        pw.Row(
          children: [
            celda(texto('${desde + i}', size: 7, color: pdf(_gris)), wN, fila),
            celda(
              texto(_nombre(e), size: 7.4, maxLines: 1),
              wNom,
              fila,
              al: pw.Alignment.centerLeft,
              pad: 5,
            ),
            for (final c in r.competencias)
              for (final h in r.hojas)
                celda(nivel(h.logros[c.id]?[e.id], 7.2), w, fila, pad: 0),
          ],
        ),
    ];
  }

  /// Quién tiene conclusión y a quién le falta (nivel en inicio sin texto).
  List<(Estudiante, Competencia, String?, String)> conclusiones(HojaCneb h) => [
    for (final e in h.estudiantes)
      for (final c in r.competencias)
        if ((h.conclusiones[c.id]?[e.id] ?? '').isNotEmpty ||
            (r.pideConclusiones && enInicio(h.logros[c.id]?[e.id], r.escala)))
          (e, c, h.logros[c.id]?[e.id], h.conclusiones[c.id]?[e.id] ?? ''),
  ];

  doc.addPage(
    pw.MultiPage(
      pageFormat: PdfPageFormat.a4.landscape,
      margin: const pw.EdgeInsets.fromLTRB(28, 26, 28, 24),
      maxPages: 200,
      header: (ctx) => ctx.pageNumber == 1
          ? pw.SizedBox()
          : pw.Padding(
              padding: const pw.EdgeInsets.only(bottom: 8),
              child: texto('${r.titulo} · ${r.alcance}', color: pdf(_gris)),
            ),
      footer: (ctx) => pw.Padding(
        padding: const pw.EdgeInsets.only(top: 8),
        child: pw.Row(
          children: [
            texto(
              'Emitido el $hoy con Kipu Docente',
              size: 7,
              color: pdf(_gris),
            ),
            pw.Spacer(),
            texto(
              'Página ${ctx.pageNumber} de ${ctx.pagesCount}',
              size: 7,
              color: pdf(_gris),
            ),
          ],
        ),
      ),
      build: (ctx) => [
        texto(
          [
            r.colegio.toUpperCase(),
            if (r.oficiales.linea.isNotEmpty) r.oficiales.linea,
          ].join('   |   '),
          size: 9,
          font: negrita,
          color: pdf(_gris),
        ),
        texto('Registro auxiliar de evaluación', size: 20, font: fuerte),
        pw.SizedBox(height: 4),
        texto(r.linea(r.alcance), size: 9, color: pdf(_gris)),
        pw.SizedBox(height: 12),
        for (final (k, h) in r.hojas.indexed) ...[
          if (k > 0) pw.NewPage(),
          for (final (b, comps) in bloquesCneb(
            r.competencias,
            (c) => h.cols(c).length,
          ).indexed) ...[
            for (final (g, lista) in grupos(h, k + b == 0).indexed) ...[
              if (b + g > 0) pw.NewPage(),
              texto(h.periodo, size: 11, font: negrita),
              pw.SizedBox(height: 5),
              ...tabla(
                h,
                comps,
                lista,
                lista.isEmpty ? 1 : h.estudiantes.indexOf(lista.first) + 1,
              ),
            ],
          ],
          if (h.logros.isNotEmpty) ...[pw.NewPage(), ...reparto(h)],
          if (conclusiones(h) case final l when l.isNotEmpty) ...[
            pw.SizedBox(height: 16),
            texto(
              'Conclusiones descriptivas · ${h.periodo}',
              size: 13,
              font: fuerte,
            ),
            pw.SizedBox(height: 7),
            pw.TableHelper.fromTextArray(
              headers: [
                'Estudiante',
                'Comp.',
                'Nivel',
                'Conclusión descriptiva',
              ],
              data: [
                for (final (e, c, v, t) in l)
                  [
                    _nombre(e),
                    codigos[c.id],
                    _ver(v),
                    t.isEmpty ? '(falta escribirla)' : t,
                  ],
              ],
              columnWidths: const {
                0: pw.FixedColumnWidth(190),
                1: pw.FixedColumnWidth(44),
                2: pw.FixedColumnWidth(44),
                3: pw.FlexColumnWidth(),
              },
              headerStyle: pw.TextStyle(font: negrita, fontSize: 8),
              headerDecoration: pw.BoxDecoration(color: suave(_tinta, .93)),
              cellStyle: const pw.TextStyle(fontSize: 8),
              cellPadding: const pw.EdgeInsets.all(4),
              cellAlignments: const {
                1: pw.Alignment.center,
                2: pw.Alignment.center,
              },
              border: pw.TableBorder.all(color: linea, width: .4),
            ),
          ],
        ],
        if (r.hojas.length > 1)
          for (var i = 0; i < r.todos.length; i += 32) ...[
            pw.NewPage(),
            texto('Avance en el año', size: 13, font: fuerte),
            pw.SizedBox(height: 7),
            ...tablaAnio(r.todos.skip(i).take(32).toList(), i + 1),
          ],
        pw.SizedBox(height: 10),
        pw.Inseparable(
          child: pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              for (final c in r.competencias)
                pw.Padding(
                  padding: const pw.EdgeInsets.only(bottom: 2),
                  child: texto(
                    '${codigos[c.id]}: ${c.nombre}',
                    size: 7.2,
                    color: pdf(_gris),
                  ),
                ),
              texto(
                [
                  for (final v in r.escala.valores)
                    '${v.codigo}: ${v.descripcion}',
                ].join('   ·   '),
                size: 7.2,
                color: pdf(_gris),
              ),
            ],
          ),
        ),
        pw.SizedBox(height: 14),
        pw.Align(
          alignment: pw.Alignment.centerRight,
          child: firmaPdf(
            r.firma,
            r.docente,
            rol: 'Docente de ${r.curso.nombre}',
            fuente: negrita,
          ),
        ),
      ],
    ),
  );
  return doc.save();
}

/// Excel con dos hojas por periodo: el registro completo y el resumen (nivel
/// y conclusión por competencia) para pasarlo al SIAGIE.
Uint8List excelRegistroCneb(ReporteCneb r) {
  final x = xl.Excel.createExcel();
  final defecto = x.getDefaultSheet()!;
  final codigos = r.codigos;
  xl.ExcelColor col(Color c) => xl.ExcelColor.fromHexString(
    'FF${(c.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0').toUpperCase()}',
  );
  final borde = xl.Border(
    borderStyle: xl.BorderStyle.Thin,
    borderColorHex: col(const Color(0xFFDADBE6)),
  );
  xl.CellStyle estilo({
    Color? fondo,
    Color texto = _tinta,
    bool negrita = false,
    int tam = 10,
    bool centro = false,
    bool bordes = true,
    bool ajustar = false,
  }) => xl.CellStyle(
    backgroundColorHex: fondo == null ? xl.ExcelColor.none : col(fondo),
    fontColorHex: col(texto),
    bold: negrita,
    fontSize: tam,
    fontFamily: 'Calibri',
    horizontalAlign: centro
        ? xl.HorizontalAlign.Center
        : xl.HorizontalAlign.Left,
    verticalAlign: xl.VerticalAlign.Center,
    textWrapping: ajustar ? xl.TextWrapping.WrapText : null,
    leftBorder: bordes ? borde : null,
    rightBorder: bordes ? borde : null,
    topBorder: bordes ? borde : null,
    bottomBorder: bordes ? borde : null,
  );
  Color claro(Color c, double t) => Color.lerp(c, Colors.white, t)!;

  void poner(xl.Sheet h, int c, int f, String? v, xl.CellStyle s) {
    final n = v == null ? null : double.tryParse(v.replaceAll(',', '.'));
    h.updateCell(
      xl.CellIndex.indexByColumnRow(columnIndex: c, rowIndex: f),
      v == null || v.isEmpty
          ? null
          : n == null
          ? xl.TextCellValue(v)
          : n == n.roundToDouble()
          ? xl.IntCellValue(n.round())
          : xl.DoubleCellValue(n),
      cellStyle: s,
    );
  }

  void unir(xl.Sheet h, int c0, int f0, int c1, int f1) {
    if (c0 == c1 && f0 == f1) return;
    h.merge(
      xl.CellIndex.indexByColumnRow(columnIndex: c0, rowIndex: f0),
      xl.CellIndex.indexByColumnRow(columnIndex: c1, rowIndex: f1),
    );
  }

  final usados = <String>{};
  var primera = true;
  xl.Sheet hoja(String nombre) {
    var n = nombre.replaceAll(RegExp(r'[\\/?*\[\]:]'), '-');
    if (n.length > 28) n = n.substring(0, 28);
    final base = n;
    for (var i = 2; !usados.add(n); i++) {
      n = '$base $i';
    }
    if (primera) {
      x.rename(defecto, n);
      primera = false;
    }
    return x[n];
  }

  void encabezado(xl.Sheet h, String titulo, String periodo, int ultima) {
    for (final (f, t, s) in [
      (
        0,
        [
          r.colegio.toUpperCase(),
          if (r.oficiales.linea.isNotEmpty) r.oficiales.linea,
        ].join('   |   '),
        estilo(negrita: true, texto: _gris, bordes: false),
      ),
      (1, titulo, estilo(negrita: true, tam: 16, bordes: false)),
      (2, r.linea(periodo), estilo(texto: _gris, bordes: false)),
    ]) {
      poner(h, 0, f, t, s);
      unir(h, 0, f, max(6, ultima), f);
    }
    h.setRowHeight(1, 26);
  }

  final gris = estilo(
    fondo: const Color(0xFFEDEDF3),
    negrita: true,
    centro: true,
  );
  const f0 = 4;

  /// Cabecera de la nómina, en las filas [f0] a [hasta], y los nombres.
  void nomina(xl.Sheet h, int hasta, List<Estudiante> lista) {
    for (var f = f0; f <= hasta; f++) {
      poner(h, 0, f, f == f0 ? 'N.°' : null, gris);
      poner(h, 1, f, f == f0 ? 'APELLIDOS Y NOMBRES' : null, gris);
    }
    unir(h, 0, f0, 0, hasta);
    unir(h, 1, f0, 1, hasta);
    for (final (i, e) in lista.indexed) {
      final f = hasta + 1 + i;
      poner(h, 0, f, '${i + 1}', estilo(centro: true, texto: _gris));
      poner(h, 1, f, _nombre(e), estilo());
    }
    h.setColumnWidth(0, 6);
    h.setColumnWidth(1, 38);
  }

  for (final h in r.hojas) {
    // Registro completo.
    final s = hoja(h.periodo);
    final total = r.competencias.fold(0, (t, c) => t + h.cols(c).length + 1);
    encabezado(s, 'Registro auxiliar de evaluación', h.periodo, total + 1);
    final fc = f0 + (h.conCapacidades ? 2 : 1); // fila de los códigos
    nomina(s, fc, h.estudiantes);
    var k = 2;
    for (final c in r.competencias) {
      final tono = r.tonos[c.id]!;
      final cols = h.cols(c);
      final banda = estilo(
        fondo: tono,
        texto: Colors.white,
        negrita: true,
        ajustar: true,
      );
      for (var i = 0; i <= cols.length; i++) {
        poner(
          s,
          k + i,
          f0,
          i == 0 ? '${codigos[c.id]} · ${c.nombre}' : null,
          banda,
        );
      }
      unir(s, k, f0, k + cols.length, f0);
      if (h.conCapacidades) {
        final sub = estilo(
          fondo: claro(tono, .78),
          tam: 9,
          centro: true,
          ajustar: true,
        );
        var j = k;
        for (final (n, l) in h.caps(c)) {
          for (var i = 0; i < l.length; i++) {
            poner(s, j + i, f0 + 1, i == 0 ? n : null, sub);
          }
          unir(s, j, f0 + 1, j + l.length - 1, f0 + 1);
          j += l.length;
        }
        poner(s, j, f0 + 1, null, sub);
      }
      for (final (i, e) in cols.indexed) {
        poner(
          s,
          k + i,
          fc,
          [e.codigo, if (h.detalle(e).isNotEmpty) h.detalle(e)].join('\n'),
          estilo(fondo: claro(tono, .88), tam: 9, centro: true, ajustar: true),
        );
        s.setColumnWidth(k + i, 13);
      }
      poner(
        s,
        k + cols.length,
        fc,
        'Nivel de logro',
        estilo(
          fondo: claro(tono, .7),
          negrita: true,
          centro: true,
          ajustar: true,
        ),
      );
      s.setColumnWidth(k + cols.length, cols.isEmpty ? 26 : 13);
      for (final (i, e) in h.estudiantes.indexed) {
        for (final (j, co) in cols.indexed) {
          final v = h.notas[co.id]?[e.id];
          final esc = r.escalaDe(co);
          poner(
            s,
            k + j,
            fc + 1 + i,
            v,
            estilo(
              centro: true,
              texto: esc != null && enInicio(v, esc) ? _rojo : _tinta,
            ),
          );
        }
        final v = h.logros[c.id]?[e.id];
        poner(
          s,
          k + cols.length,
          fc + 1 + i,
          v,
          estilo(
            centro: true,
            negrita: true,
            fondo: claro(tono, .92),
            texto: enInicio(v, r.escala) ? _rojo : _tinta,
          ),
        );
      }
      k += cols.length + 1;
    }
    s.setRowHeight(f0, 48);
    s.setRowHeight(fc, 58);
    if (h.conCapacidades) s.setRowHeight(f0 + 1, 44);
    firmaExcel(
      s,
      fc + 2 + h.estudiantes.length,
      r.firma,
      r.docente,
      rol: 'Docente de ${r.curso.nombre}',
      columna: 1,
    );

    // Resumen: nivel y conclusión de cada competencia.
    final z = hoja('Resumen ${h.periodo}');
    final con = r.conConclusiones;
    final paso = con ? 2 : 1;
    encabezado(
      z,
      con ? 'Niveles de logro y conclusiones' : 'Niveles de logro',
      h.periodo,
      r.competencias.length * paso + 1,
    );
    nomina(z, f0 + 1, h.estudiantes);
    for (final (j, c) in r.competencias.indexed) {
      final tono = r.tonos[c.id]!;
      final a = 2 + j * paso;
      final banda = estilo(
        fondo: tono,
        texto: Colors.white,
        negrita: true,
        ajustar: true,
      );
      poner(z, a, f0, '${codigos[c.id]} · ${c.nombre}', banda);
      if (con) {
        poner(z, a + 1, f0, null, banda);
        unir(z, a, f0, a + 1, f0);
      }
      final sub = estilo(fondo: claro(tono, .8), negrita: true, centro: true);
      poner(z, a, f0 + 1, 'Nivel', sub);
      z.setColumnWidth(a, con ? 9 : 26);
      if (con) {
        poner(z, a + 1, f0 + 1, 'Conclusión descriptiva', sub);
        z.setColumnWidth(a + 1, 46);
      }
      for (final (i, e) in h.estudiantes.indexed) {
        final v = h.logros[c.id]?[e.id];
        poner(
          z,
          a,
          f0 + 2 + i,
          v,
          estilo(
            centro: true,
            negrita: true,
            texto: enInicio(v, r.escala) ? _rojo : _tinta,
          ),
        );
        if (con) {
          poner(
            z,
            a + 1,
            f0 + 2 + i,
            h.conclusiones[c.id]?[e.id],
            estilo(tam: 9, ajustar: true),
          );
        }
      }
    }
    z.setRowHeight(f0, 34);
    // Cuántos estudiantes hay en cada nivel.
    final pie = f0 + 3 + h.estudiantes.length;
    for (final (i, v) in r.escala.valores.indexed) {
      poner(z, 1, pie + i, '${v.codigo}: ${v.descripcion}', gris);
      for (final (j, c) in r.competencias.indexed) {
        poner(
          z,
          2 + j * paso,
          pie + i,
          '${h.conteo(c, r.escala)[i]}',
          estilo(centro: true, negrita: true),
        );
      }
    }
  }

  // Año completo: cómo avanza cada competencia.
  if (r.hojas.length > 1) {
    final s = hoja('Avance del año');
    encabezado(
      s,
      'Avance en el año',
      r.alcance,
      r.competencias.length * r.hojas.length + 1,
    );
    nomina(s, f0 + 1, r.todos);
    for (final (j, c) in r.competencias.indexed) {
      final tono = r.tonos[c.id]!;
      final a = 2 + j * r.hojas.length;
      for (final (k, h) in r.hojas.indexed) {
        poner(
          s,
          a + k,
          f0,
          k == 0 ? '${codigos[c.id]} · ${c.corto}' : null,
          estilo(
            fondo: tono,
            texto: Colors.white,
            negrita: true,
            ajustar: true,
          ),
        );
        poner(
          s,
          a + k,
          f0 + 1,
          h.periodo.split(' ').first,
          estilo(fondo: claro(tono, .8), negrita: true, centro: true),
        );
        s.setColumnWidth(a + k, 8);
        for (final (i, e) in r.todos.indexed) {
          final v = h.logros[c.id]?[e.id];
          poner(
            s,
            a + k,
            f0 + 2 + i,
            v,
            estilo(centro: true, texto: enInicio(v, r.escala) ? _rojo : _tinta),
          );
        }
      }
      unir(s, a, f0, a + r.hojas.length - 1, f0);
    }
    s.setRowHeight(f0, 34);
  }
  return Uint8List.fromList(x.encode()!);
}
