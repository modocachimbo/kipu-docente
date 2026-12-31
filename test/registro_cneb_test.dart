import 'package:drift/drift.dart' show Value, driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:excel/excel.dart' as xl;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:kipu/data/cneb.dart';
import 'package:kipu/data/columnas.dart';
import 'package:kipu/data/columnas_db.dart';
import 'package:kipu/data/database.dart';
import 'package:kipu/data/instrumentos.dart' show nivelesEducativos;
import 'package:kipu/data/modelos_conclusion.dart';
import 'package:kipu/data/paises.dart';
import 'package:kipu/data/planificacion.dart' show capacidadesCneb;
import 'package:kipu/data/registro.dart';
import 'package:kipu/data/registro_cneb.dart';
import 'package:kipu/data/respaldo.dart';
import 'package:kipu/screens/registro_cneb_exportar.dart';

final _escalas = {for (final e in peru.escalas) e.id: e};
final _letras = _escalas['cneb']!, _veinte = _escalas['vigesimal']!;

Curso _curso({
  String nivel = 'Secundaria',
  String grado = '3.° año',
  String? area = 'Ciencia y Tecnología',
}) => Curso(
  id: 1,
  colegioId: 1,
  nivel: nivel,
  grado: grado,
  seccion: 'A',
  nombre: 'Química',
  area: area,
  creado: DateTime(2026),
);

RegistroColumna _col(
  int id,
  String codigo,
  String escala, {
  String tipo = 'nota',
}) => RegistroColumna(
  id: id,
  cursoId: 1,
  periodo: 1,
  orden: id,
  codigo: codigo,
  tipo: tipo,
  escala: escala,
  enEquipo: false,
  fijada: false,
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    await initializeDateFormatting('es_PE');
  });

  test('competencias por área del curso, con las transversales', () {
    expect(competenciasDelCurso(_curso()), ['indaga', 'explica', 'disena']);
    expect(competenciasDelCurso(_curso(area: null)), isEmpty);
    expect(competenciasDelCurso(_curso(area: 'Robótica')), isEmpty);
    expect(
      codigosCompetencias(
        ModeloRegistro(competencias: competenciasDelCurso(_curso())).lista,
      ).values,
      ['C1', 'C2', 'C3'],
    );
    expect(transversales('Secundaria').map((c) => c.id), ['tic', 'autonomo']);
  });

  test('en cada periodo se ven solo las competencias que se trabajan', () {
    var m = ModeloRegistro(
      cneb: true,
      competencias: competenciasDelCurso(_curso()),
    );
    List<String> ver(int p) => [
      for (final c in m.visibles(
        p,
        {
          'indaga': [_col(1, 'F1', 'cneb')],
        },
        p == 1
            ? {
                'disena': {1: 'A'},
              }
            : {},
      ))
        c.id,
    ];
    expect(ver(1), ['indaga', 'disena']);
    m = ModeloRegistro.deTexto(m.abrir(2, 'explica').abrir(2, 'tic').aTexto());
    expect(ver(2), ['indaga', 'explica', 'tic']);
    expect(ver(1), ['indaga', 'disena']);
    m = m.cerrar(2, 'tic');
    expect(ver(2), ['indaga', 'explica']);
  });

  test('la columna de conclusión es opcional y se recuerda', () {
    expect(ModeloRegistro.deTexto('{"modelo":"cneb"}').conclusiones, isFalse);
    final m = const ModeloRegistro(cneb: true).copiar(conclusiones: true);
    expect(ModeloRegistro.deTexto(m.aTexto()).conclusiones, isTrue);
  });

  test('4 modelos de conclusión por nivel, competencia y nivel educativo', () {
    final e = Estudiante(
      id: 1,
      cursoId: 1,
      apellidos: 'ROJAS',
      nombres: 'MAXIMILIANA ROSA',
      desde: 1,
      creado: DateTime(2026),
    );
    List<String> ver(Competencia c, String n, Escala s, String? v) =>
        modelosConclusion(
          comp: c,
          nivelEducativo: n,
          escala: s,
          logro: v,
          estudiante: e,
        );
    var combinaciones = 0;
    for (final c in competenciasCneb) {
      for (final n in c.areas.keys) {
        final vistos = <String>{};
        for (final (letra, nota) in [
          ('AD', '19'),
          ('A', '15'),
          ('B', '12'),
          ('C', '7'),
        ]) {
          final l = ver(c, n, _letras, letra);
          expect(l, hasLength(4), reason: '${c.id} $n $letra');
          expect(ver(c, n, _veinte, nota), l, reason: '${c.id} $n $nota');
          for (final t in l) {
            expect(t.length, lessThanOrEqualTo(maxConclusion), reason: t);
            expect(t, contains('Maximiliana'));
            expect(t, isNot(contains('  ')));
            expect(vistos.add(t), isTrue, reason: 'repetido: $t');
          }
          combinaciones++;
        }
        expect(ver(c, n, _letras, null), isEmpty);
      }
    }
    expect(combinaciones, greaterThan(200));
  });

  test('plantilla de descripciones: se llena, se lee y avisa lo que falla', () {
    final comps = [
      for (final c in competenciasCneb)
        if (competenciasDelCurso(_curso()).contains(c.id)) c,
    ];
    final x = xl.Excel.decodeBytes(plantillaConclusiones(comps));
    final h = x.tables['Descripciones']!;
    expect(h.rows, hasLength(13));
    expect(leerConclusiones(x.encode()!).modelos, isEmpty);
    void poner(int fila, String t) => h.updateCell(
      xl.CellIndex.indexByColumnRow(columnIndex: 2, rowIndex: fila),
      xl.TextCellValue(t),
    );
    poner(1, '{nombre} investiga con autonomía');
    poner(4, 'x' * (maxConclusion + 1));
    h.appendRow([
      xl.TextCellValue('En inicio'),
      null,
      xl.TextCellValue('Necesita apoyo, {Nombre}'),
    ]);
    h.appendRow([xl.TextCellValue('Z'), null, xl.TextCellValue('Sin nivel')]);
    h.appendRow([
      xl.TextCellValue('A'),
      xl.TextCellValue('Vuela alto'),
      xl.TextCellValue('Otra'),
    ]);
    final r = leerConclusiones(x.encode()!);
    expect(r.modelos, [
      const ModeloPropio(0, 'indaga', '{nombre} investiga con autonomía'),
      const ModeloPropio(3, '', 'Necesita apoyo, {Nombre}'),
    ]);
    expect((r.sinNivel, r.sinCompetencia, r.largos), (1, 1, 1));
  });

  test('un Excel propio, con otro orden y sin competencia', () {
    final x = xl.Excel.createExcel();
    final h = x[x.getDefaultSheet()!];
    h.appendRow([xl.TextCellValue('I.E. Mi colegio')]);
    h.appendRow([
      xl.TextCellValue('Conclusión descriptiva'),
      xl.TextCellValue('Nivel de logro'),
    ]);
    h.appendRow([xl.TextCellValue('Avanza bien'), xl.TextCellValue('b')]);
    expect(leerConclusiones(x.encode()!).modelos, [
      const ModeloPropio(2, '', 'Avanza bien'),
    ]);
  });

  test('el nombre del estudiante se cambia al guardar y al usar', () {
    Estudiante e(String n) => Estudiante(
      id: 1,
      cursoId: 1,
      apellidos: 'ROJAS',
      nombres: n,
      desde: 1,
      creado: DateTime(2026),
    );
    final t = quitarNombre('Ana lee. Con Ana, analiza bananas.', e('ANA LUZ'));
    expect(t, '{nombre} lee. Con {nombre}, analiza bananas.');
    expect(
      ModeloPropio(1, '', t).para(e('PEDRO')),
      'Pedro lee. Con Pedro, analiza bananas.',
    );
  });

  test('0 a 20 desde 2027, a partir de 2.° de primaria', () {
    expect(escalaCnebSugerida(_curso(), 2026), 'cneb');
    expect(escalaCnebSugerida(_curso(), 2027), 'vigesimal');
    Curso p(String g) => _curso(nivel: 'Primaria', grado: g);
    expect(escalaCnebSugerida(p('1.° grado'), 2027), 'cneb');
    expect(escalaCnebSugerida(p('2.° grado'), 2027), 'vigesimal');
    expect(
      escalaCnebSugerida(_curso(nivel: 'Inicial', grado: '5 años'), 2027),
      'cneb',
    );
  });

  test('la sugerencia no promedia letras y no cuenta lo vacío', () {
    List<Evidencia> ev(List<(String, String?)> l) => [
      for (final (i, (esc, v)) in l.indexed)
        (
          columna: _col(i + 1, 'F${i + 1}', esc),
          escala: _escalas[esc]!,
          valor: v,
        ),
    ];
    expect(
      sugerirLogro(
        ev([('cneb', 'B'), ('cneb', 'B'), ('cneb', 'AD'), ('cneb', null)]),
        _letras,
      ).valor,
      'B',
    );
    // Con empate vale la evidencia más reciente.
    expect(
      sugerirLogro(ev([('cneb', 'A'), ('cneb', 'C')]), _letras).valor,
      'C',
    );
    expect(
      sugerirLogro(ev([('cneb', 'C'), ('cneb', 'A')]), _letras).valor,
      'A',
    );
    // Notas de 0 a 20 pasadas a letras.
    expect(
      sugerirLogro(
        ev([('vigesimal', '19'), ('vigesimal', '20')]),
        _letras,
      ).valor,
      'AD',
    );
    // Con nivel en números, el promedio.
    expect(
      sugerirLogro(
        ev([('vigesimal', '12'), ('vigesimal', '16')]),
        _veinte,
      ).valor,
      '14',
    );
    expect(sugerirLogro(ev([('cneb', null)]), _letras).valor, isNull);
    expect(sugerirLogro(const [], _letras).valor, isNull);
  });

  test(
    'todos los niveles y áreas del CNEB tienen competencias y capacidades',
    () {
      expect(competenciasCneb.length, 31);
      for (final c in competenciasCneb) {
        expect(capacidadesCneb[c.id], isNotEmpty, reason: c.id);
      }
      expect(
        {
          for (final n in nivelesEducativos)
            n: competenciasPorArea(n).values.expand((l) => l).length,
        },
        {'Inicial': 14, 'Primaria': 30, 'Secundaria': 31},
      );
      // Cada área de Kipu arma su registro; Tutoría no tiene competencias.
      for (final MapEntry(key: n, value: areas) in peru.areas.entries) {
        for (final a in areas.where((a) => a != 'Tutoría')) {
          expect(
            competenciasDelCurso(_curso(nivel: n, area: a)),
            isNotEmpty,
            reason: '$n · $a',
          );
        }
        expect(transversales(n).length, 2, reason: n);
      }
    },
  );

  test('en inicio: C o menos de 11', () {
    expect(enInicio('C', _letras), isTrue);
    expect(enInicio('B', _letras), isFalse);
    expect(enInicio('10', _veinte), isTrue);
    expect(enInicio('11', _veinte), isFalse);
    expect(enInicio(null, _letras), isFalse);
  });

  test('reparte las columnas: las calculadas no son evidencia', () {
    final comps = [competenciaPorId('indaga')!, competenciaPorId('explica')!];
    final r = repartirPorCompetencia(
      comps,
      [
        _col(1, 'F1', 'cneb'),
        _col(2, 'F2', 'cneb'),
        _col(3, 'Prom', 'vigesimal', tipo: 'calculada'),
        _col(4, 'F3', 'cneb'),
      ],
      const {
        1: ConfigColumna(competencia: 'indaga'),
        3: ConfigColumna(competencia: 'indaga'),
        4: ConfigColumna(competencia: 'cantidad'),
      },
      const {},
    );
    expect(r.evidencias['indaga']!.map((c) => c.codigo), ['F1']);
    expect(r.otras.map((c) => c.codigo), ['F2', 'Prom', 'F3']);
  });

  test('dentro de la competencia, por capacidad; al final las combinadas', () {
    final caps = capacidadesCneb['indaga']!;
    final cfg = {
      1: const ConfigColumna(competencia: 'indaga'),
      2: ConfigColumna(competencia: 'indaga', capacidad: caps[3]),
      3: ConfigColumna(competencia: 'indaga', capacidad: caps[0]),
      4: const ConfigColumna(competencia: 'indaga', capacidad: 'Una mía'),
    };
    final cols = [for (var i = 1; i <= 4; i++) _col(i, 'F$i', 'cneb')];
    final r = repartirPorCompetencia(
      [competenciaPorId('indaga')!],
      cols,
      cfg,
      const {},
    );
    expect(r.evidencias['indaga']!.map((c) => c.codigo), [
      'F3',
      'F2',
      'F4',
      'F1',
    ]);
    expect(porCapacidad('indaga', cols, cfg).map((g) => g.$1), [
      caps[0],
      caps[3],
      'Una mía',
      '',
    ]);
  });

  test('cuenta estudiantes por nivel, en letras y en números', () {
    expect(contarNiveles(['AD', 'A', 'A', 'C', null], _letras), [1, 2, 0, 1]);
    expect(contarNiveles(['20', '17.5', '11', '10', '0'], _veinte), [
      1,
      1,
      1,
      2,
    ]);
  });

  test('ciclo de la EBR y línea oficial del encabezado', () {
    expect(cicloEbr(_curso(grado: '2.° año')), 'VI');
    expect(cicloEbr(_curso()), 'VII');
    expect(cicloEbr(_curso(nivel: 'Primaria', grado: '4.° grado')), 'IV');
    expect(cicloEbr(_curso(nivel: 'Inicial', grado: '5 años')), 'II');
    expect(
      const DatosOficiales(dre: 'Lima', ugel: 'UGEL 09', codigo: '0123').linea,
      'DRE Lima · UGEL 09 · Código modular 0123',
    );
    expect(DatosOficiales.deTexto(null).linea, '');
  });

  test('ninguna competencia se parte al armar las hojas del PDF', () {
    final comps = competenciasCneb.take(6).toList();
    final b = bloquesCneb(comps, (_) => 6, maximo: 18);
    expect(b.map((x) => x.length), [2, 2, 2]);
    expect(bloquesCneb(comps, (_) => 40).length, 6);
  });

  group('en la base', () {
    late KipuDb db;
    late int curso, est;
    setUp(() async {
      db = KipuDb(NativeDatabase.memory());
      final col = await db.crearColegio('I.E. Prueba', null);
      curso = await db.crearCurso(
        CursosCompanion.insert(
          colegioId: col,
          nivel: 'Secundaria',
          grado: '3.° año',
          seccion: 'A',
          nombre: 'Química',
          area: const Value('Ciencia y Tecnología'),
        ),
      );
      est = await db
          .into(db.estudiantes)
          .insert(
            EstudiantesCompanion.insert(
              cursoId: curso,
              apellidos: 'QUISPE',
              nombres: 'Lucía',
            ),
          );
    });
    tearDown(() => db.close());

    test('los cursos que ya existen siguen con el registro libre', () async {
      expect((await db.leerModeloRegistro(curso)).cneb, isFalse);
    });

    test('nivel y conclusión: poner, cambiar, quitar, por periodo', () async {
      await db.ponerLogros(1, 'indaga', {est: 'C'});
      await db.ponerLogros(1, 'indaga', {est: 'B'});
      await db.ponerLogros(2, 'indaga', {est: 'A'});
      expect(await db.verLogros(curso, 1).first, {
        'indaga': {est: 'B'},
      });
      await db.ponerLogros(1, 'indaga', {est: null});
      expect(await db.verLogros(curso, 1).first, isEmpty);
      expect((await db.verLogros(curso, 2).first)['indaga'], {est: 'A'});

      await db.guardarConclusion(curso, 1, 'indaga', est, ' Necesita apoyo ');
      expect((await db.verConclusiones(curso, 1).first)['indaga'], {
        est: 'Necesita apoyo',
      });
      expect(await db.verConclusiones(curso, 2).first, isEmpty);
      await db.guardarConclusion(curso, 1, 'indaga', est, '');
      expect(await db.verConclusiones(curso, 1).first, isEmpty);
    });

    test('cuenta en inicio también con notas de 0 a 20', () async {
      await db.ponerLogros(1, 'indaga', {est: '10'});
      expect((await db.verIndicadoresCursos().first)[curso]!.enC, 1);
      await db.ponerLogros(1, 'indaga', {est: '11'});
      expect((await db.verIndicadoresCursos().first)[curso]!.enC, 0);
    });

    test('conclusiones de todo el salón: se guardan y se quitan', () async {
      await db.guardarConclusion(curso, 1, 'indaga', est, 'Mía');
      await db.guardarConclusiones(curso, 1, 'indaga', {900: 'Uno', 901: ' '});
      await db.guardarConclusiones(curso, 2, 'indaga', {900: 'Otro periodo'});
      expect((await db.verConclusiones(curso, 1).first)['indaga'], {
        est: 'Mía',
        900: 'Uno',
      });
      await db.guardarConclusiones(curso, 1, 'indaga', {900: ''});
      expect((await db.verConclusiones(curso, 1).first)['indaga'], {
        est: 'Mía',
      });
    });

    test('mis modelos se guardan y no van en la copia anónima', () async {
      const l = [ModeloPropio(3, 'indaga', '{nombre} necesita apoyo')];
      await db.guardarModelosPropios(l);
      expect(await db.leerModelosPropios(), l);
      final c = await db.crearCopia(dispositivo: 'x', anonima: true);
      final otra = KipuDb(NativeDatabase.memory());
      await otra.restaurarCopia(c.bytes);
      expect(await otra.leerModelosPropios(), isEmpty);
      await otra.close();
    });

    test('la copia anónima oculta las conclusiones', () async {
      await db.guardarConclusion(
        curso,
        1,
        'indaga',
        est,
        'Lucía necesita apoyo',
      );
      final copia = await db.crearCopia(dispositivo: 'x', anonima: true);
      final otra = KipuDb(NativeDatabase.memory());
      addTearDown(otra.close);
      await otra.restaurarCopia(copia.bytes);
      expect(await otra.verConclusiones(curso, 1).first, isEmpty);
    });

    test('al borrar el curso se van su modelo y sus conclusiones', () async {
      await db.guardarModeloRegistro(curso, const ModeloRegistro(cneb: true));
      await db.guardarConclusion(curso, 1, 'indaga', est, 'Texto');
      await db.borrarCurso(curso);
      expect(await db.leerAjuste('registro_modelo_$curso'), isNull);
      expect(await db.leerAjuste('conclusiones_cneb_$curso'), isNull);
    });

    test('importar columnas conserva la competencia', () async {
      final id = await db.crearColumna(
        RegistroColumnasCompanion.insert(
          cursoId: curso,
          periodo: 1,
          orden: 0,
          codigo: 'F1',
        ),
      );
      await db.guardarConfigColumna(
        id,
        const ConfigColumna(competencia: 'indaga'),
      );
      await db.copiarColumnas(await db.verColumnas(curso, 1).first, curso, 2);
      final copia = (await db.verColumnas(curso, 2).first).single;
      expect((await db.leerConfigColumna(copia.id)).competencia, 'indaga');
    });
  });

  test('sale en PDF y en Excel, con el resumen para el SIAGIE', () async {
    final comps = ModeloRegistro(competencias: competenciasDelCurso(_curso()))
        .lista;
    final ests = [
      for (var i = 1; i <= 30; i++)
        Estudiante(
          id: i,
          cursoId: 1,
          apellidos: 'QUISPE $i',
          nombres: 'Lucía',
          desde: 1,
          creado: DateTime(2026),
        ),
    ];
    HojaCneb hoja(String p) => HojaCneb(
      periodo: p,
      estudiantes: ests,
      evidencias: {
        'indaga': [_col(1, 'F1', 'vigesimal'), _col(2, 'T1', 'cneb')],
        'explica': [for (var i = 3; i < 16; i++) _col(i, 'E$i', 'vigesimal')],
      },
      notas: {
        1: {1: '15.5', 2: '8'},
        2: {1: 'AD'},
      },
      logros: {
        'indaga': {1: 'A', 2: 'C'},
      },
      conclusiones: {
        'indaga': {2: 'x' * maxConclusion},
      },
    );
    final r = ReporteCneb(
      colegio: 'I.E. Prueba',
      curso: _curso(),
      docente: 'Prof. Ramos',
      alcance: 'Año completo',
      competencias: comps,
      tonos: {for (final c in comps) c.id: Colors.teal},
      escala: _letras,
      escalaDe: (c) => _escalas[c.escala],
      hojas: [hoja('1.° bimestre'), hoja('2.° bimestre')],
    );
    final pdf = await pdfRegistroCneb(r);
    expect(String.fromCharCodes(pdf.take(4)), '%PDF');
    final x = xl.Excel.decodeBytes(excelRegistroCneb(r));
    expect(x.tables.keys, [
      '1.° bimestre',
      'Resumen 1.° bimestre',
      '2.° bimestre',
      'Resumen 2.° bimestre',
      'Avance del año',
    ]);
    final z = x.tables['Resumen 1.° bimestre']!;
    expect('${z.rows[7][1]!.value}', 'QUISPE 2, Lucía');
    expect('${z.rows[7][2]!.value}', 'C');
    expect('${z.rows[7][3]!.value}', 'x' * maxConclusion);
  });
}
