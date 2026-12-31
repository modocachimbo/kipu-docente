import 'package:drift/drift.dart' show Value, driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kipu/data/academico.dart';
import 'package:kipu/data/database.dart';
import 'package:kipu/data/demo.dart';
import 'package:kipu/data/diario_db.dart';
import 'package:kipu/data/pasar_anio.dart';
import 'package:kipu/data/registro_cneb.dart';
import 'package:kipu/data/respaldo.dart';

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  late KipuDb db;
  late int colegio;

  Future<int> curso(String grado, String nombre, {String seccion = 'B'}) =>
      db.crearCurso(
        CursosCompanion.insert(
          colegioId: colegio,
          nivel: 'Secundaria',
          grado: grado,
          seccion: seccion,
          nombre: nombre,
          area: const Value('Ciencia y Tecnología'),
          anio: const Value(2026),
        ),
      );
  Future<int> alumno(int curso, String apellidos, {int? hasta}) =>
      db.guardarEstudiante(
        EstudiantesCompanion.insert(
          cursoId: curso,
          apellidos: apellidos,
          nombres: 'Ana',
          apoderado: const Value('Rosa'),
          telefono: const Value('987654321'),
          nacimiento: const Value('2012-05-10'),
          observaciones: const Value('Nota de 2026'),
          hasta: Value(hasta),
        ),
      );
  Future<List<String>> visibles() async => ([
    for (final c in await db.verCursos().first)
      '${c.curso.grado} ${c.curso.seccion} ${c.curso.nombre} '
          '${c.totalEstudiantes}',
  ]..sort());

  setUp(() async {
    db = KipuDb(NativeDatabase.memory());
    colegio = await db.crearColegio('I.E. Uno', null);
  });
  tearDown(() => db.close());

  test('suben de grado con sus datos y 2026 queda igual', () async {
    final q = await curso('3.° año', 'Química');
    final f = await curso('3.° año', 'Física');
    final quinto = await curso('5.° año', 'Química');
    for (final c in [q, f]) {
      await alumno(c, 'ROJAS');
      await alumno(c, 'DÍAZ');
      await alumno(c, 'PAZ');
      await alumno(c, 'RETIRADO', hasta: 2);
    }
    await alumno(quinto, 'EGRESA');
    await db.guardarModeloRegistro(
      q,
      const ModeloRegistro(
        cneb: true,
        competencias: ['indaga'],
        abiertas: {
          1: ['indaga'],
        },
        conclusiones: true,
      ),
    );
    expect((await db.verAnios().first).activo, 2026);

    final secciones = await db.seccionesDe(2026);
    expect([for (final s in secciones) s.sugerido], [Paso.suben, Paso.no]);
    expect(secciones.first.estudiantes, hasLength(3));
    expect(secciones.first.cursos, hasLength(2));
    final repite = claveEstudiante(
      secciones.first.estudiantes.firstWhere((e) => e.apellidos == 'PAZ'),
    );
    final r = await db.pasarDeAnio(
      desde: 2026,
      hacia: 2027,
      planes: [
        (secciones[0], PlanSeccion(Paso.suben, 'A', {repite})),
        (secciones[1], const PlanSeccion(Paso.listaNueva, 'B')),
      ],
    );
    expect((r.cursos.length, r.estudiantes, r.yaEstaban), (3, 2, 0));
    final a = await db.verAnios().first;
    expect(a.activo, 2027);
    expect(a.anios, [2027, 2026]);
    expect(await visibles(), [
      '4.° año A Física 2',
      '4.° año A Química 2',
      '5.° año B Química 0',
    ]);
    final nuevo = (await db.verCursos().first)
        .firstWhere(
          (c) => c.curso.nombre == 'Química' && c.totalEstudiantes > 0,
        )
        .curso;
    final e = (await db.verEstudiantes(nuevo.id).first).first;
    expect(
      (e.apellidos, e.apoderado, e.telefono, e.nacimiento, e.observaciones),
      ('DÍAZ', 'Rosa', '987654321', '2012-05-10', null),
    );
    // El registro nuevo es CNEB, de 0 a 20 y sin competencias abiertas.
    final m = await db.leerModeloRegistro(nuevo.id);
    expect((m.cneb, m.escala, m.conclusiones), (true, 'vigesimal', true));
    expect(m.abiertas, isEmpty);
    // Cumpleaños y buscador no repiten al estudiante de los dos años.
    expect(await db.buscarEstudiantes('ROJAS'), hasLength(2));
    expect(await db.estudiantesConCumple(), hasLength(4));

    // 2026 sigue como estaba, y se puede deshacer.
    await db.guardarAjuste('anio_activo', '2026');
    expect(await visibles(), [
      '3.° año B Física 4',
      '3.° año B Química 4',
      '5.° año B Química 1',
    ]);
    await db.deshacerAnio(r);
    expect((await db.verAnios().first).anios, [2026]);
    expect((await db.verAnios().first).activo, 2026);
    expect(await db.leerAjuste('academico_2027'), isNull);
  });

  test('pasar dos veces no duplica cursos', () async {
    await alumno(await curso('1.° año', 'Biología'), 'ROJAS');
    final s = await db.seccionesDe(2026);
    final planes = [(s.first, const PlanSeccion(Paso.suben, 'B'))];
    await db.pasarDeAnio(desde: 2026, hacia: 2027, planes: planes);
    final r = await db.pasarDeAnio(desde: 2026, hacia: 2027, planes: planes);
    expect((r.cursos.length, r.yaEstaban), (0, 1));
    expect(await visibles(), ['2.° año B Biología 1']);
  });

  test('avisa si un curso quedaría dos veces', () async {
    await curso('4.° año', 'Química');
    await curso('5.° año', 'Química');
    final s = await db.seccionesDe(2026);
    List<String> ver(Paso a, Paso b, [String sec = 'B']) => cursosRepetidos([
      (s[0], PlanSeccion(a, 'B')),
      (s[1], PlanSeccion(b, sec)),
    ]);
    expect(ver(Paso.suben, Paso.listaNueva), ['5.° año B · Química']);
    expect(ver(Paso.suben, Paso.listaNueva, 'A'), isEmpty);
    expect(ver(Paso.suben, Paso.no), isEmpty);
  });

  test('las escalas pasan al año nuevo y las fechas no', () async {
    await curso('1.° año', 'Biología');
    final c = await db.verConfigAcademica(2026).first;
    await db.guardarConfigAcademica(
      c.copiar(
        inicio: '2026-03-16',
        escalaPorDefecto: 'vigesimal',
        configurado: true,
        periodos: [const Periodo('1.° ciclo', inicio: '2026-03-16')],
      ),
    );
    final s = await db.seccionesDe(2026);
    await db.pasarDeAnio(
      desde: 2026,
      hacia: 2027,
      planes: [(s.first, const PlanSeccion(Paso.suben, 'B'))],
    );
    final n = await db.verConfigAcademica(2027).first;
    expect(
      (n.escalaPorDefecto, n.inicio, n.configurado),
      ('vigesimal', null, false),
    );
    expect(
      (n.periodos.single.nombre, n.periodos.single.inicio),
      ('1.° ciclo', null),
    );
  });

  test('cursos sin año (datos y copias de antes) no desaparecen', () async {
    final c = await curso('1.° año', 'Biología');
    await db.customStatement(
      'UPDATE cursos SET anio = NULL, creado = ? WHERE id = ?',
      [DateTime(2025, 6).millisecondsSinceEpoch ~/ 1000, c],
    );
    final copia = await db.crearCopia(dispositivo: 'x');
    final otra = KipuDb(NativeDatabase.memory());
    addTearDown(otra.close);
    await otra.restaurarCopia(copia.bytes);
    expect(await otra.verCursos().first, hasLength(1));
    expect((await otra.verAnios().first).activo, 2025);
    // Con un año elegido, van a ese.
    await db.guardarAjuste('anio_activo', '2026');
    await db.ponerAnioACursos();
    expect((await db.verCursos().first).single.curso.anio, 2026);
  });

  test('los datos de ejemplo pasan de año completos', () async {
    final demo = KipuDb(NativeDatabase.memory());
    addTearDown(demo.close);
    await cargarDatosDeEjemplo(demo);
    final anio = (await demo.verAnios().first).activo;
    final antes = await demo.verCursos().first;
    final s = await demo.seccionesDe(anio);
    final r = await demo.pasarDeAnio(
      desde: anio,
      hacia: anio + 1,
      planes: [for (final x in s) (x, PlanSeccion(x.sugerido, x.seccion))],
    );
    expect(r.cursos, isNotEmpty);
    expect(await demo.verHorario().first, isEmpty);
    await demo.deshacerAnio(r);
    expect(await demo.verCursos().first, hasLength(antes.length));
    expect(await demo.verHorario().first, isNotEmpty);
  });
}
