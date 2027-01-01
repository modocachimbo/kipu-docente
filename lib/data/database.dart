import 'dart:math';

import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';

part 'database.g.dart';

/// ¿Un evento del [inicio] que se repite así ([repetir]) cae en [fecha]?
/// Fechas en yyyy-MM-dd.
bool ocurreEl(String inicio, String? repetir, String fecha) {
  if (fecha == inicio) return true;
  if (repetir == null || fecha.compareTo(inicio) < 0) return false;
  DateTime d(String x) => DateTime.utc(
    int.parse(x.substring(0, 4)),
    int.parse(x.substring(5, 7)),
    int.parse(x.substring(8, 10)),
  );
  final a = d(inicio), b = d(fecha);
  return switch (repetir) {
    'semanal' => b.difference(a).inDays % 7 == 0,
    'mensual' => b.day == a.day,
    'anual' => b.day == a.day && b.month == a.month,
    'diario' => true,
    _ => false,
  };
}

/// Pares clave-valor: perfil del docente y preferencias.
class Ajustes extends Table {
  TextColumn get clave => text()();
  TextColumn get valor => text()();

  @override
  Set<Column> get primaryKey => {clave};
}

class Colegios extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get nombre => text().withLength(min: 1, max: 120)();
  TextColumn get lugar => text().nullable()();
  IntColumn get color => integer().nullable()(); // ARGB; null = automático
  TextColumn get pais =>
      text().withDefault(const Constant('PE'))(); // código, ver paises.dart
  DateTimeColumn get creado => dateTime().withDefault(currentDateAndTime)();
}

class Cursos extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get colegioId =>
      integer().references(Colegios, #id, onDelete: KeyAction.cascade)();
  TextColumn get nivel => text()(); // Inicial, Primaria, Secundaria
  TextColumn get grado => text()(); // 1.° grado, 4.° año, 5 años...
  TextColumn get seccion => text()(); // A, B, C...
  TextColumn get nombre => text().withLength(min: 1, max: 120)();
  TextColumn get area => text().nullable()(); // Ciencia y Tecnología...
  // Tutor/a del aula: se guarda igual en todos los cursos de la misma sección.
  TextColumn get tutor => text().nullable()();
  TextColumn get tutorCelular => text().nullable()();

  /// Año escolar. Mis cursos y el resto de la app muestran un año a la vez.
  IntColumn get anio => integer().nullable()();
  DateTimeColumn get creado => dateTime().withDefault(currentDateAndTime)();
}

class Estudiantes extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get cursoId =>
      integer().references(Cursos, #id, onDelete: KeyAction.cascade)();
  TextColumn get apellidos => text()();
  TextColumn get nombres => text()();
  TextColumn get dni => text().nullable()();
  TextColumn get apoderado => text().nullable()();
  TextColumn get parentesco => text().nullable()(); // Madre, Padre...
  TextColumn get telefono => text().nullable()();
  TextColumn get apoderado2 => text().nullable()();
  TextColumn get parentesco2 => text().nullable()();
  TextColumn get telefono2 => text().nullable()();
  TextColumn get nacimiento => text().nullable()(); // yyyy-MM-dd
  TextColumn get observaciones => text().nullable()();
  // Acceso a la app de estudio: ID solo de números y contraseña inicial.
  TextColumn get codigo => text().nullable()();
  TextColumn get clave => text().nullable()();
  BlobColumn get foto => blob().nullable()(); // JPG o PNG pequeño
  // Periodo en que entró al curso y, si se retiró, desde cuál ya no está.
  IntColumn get desde => integer().withDefault(const Constant(1))();
  IntColumn get hasta => integer().nullable()();
  DateTimeColumn get creado => dateTime().withDefault(currentDateAndTime)();
}

/// Un registro por estudiante y día. Estado: P presente, T tarde, F falta, J justificada.
class Asistencias extends Table {
  IntColumn get estudianteId =>
      integer().references(Estudiantes, #id, onDelete: KeyAction.cascade)();
  TextColumn get fecha => text()(); // yyyy-MM-dd
  TextColumn get estado => text().withLength(min: 1, max: 1)();
  TextColumn get motivo => text().nullable()(); // Salud, Viaje...
  TextColumn get nota => text().nullable()();

  @override
  Set<Column> get primaryKey => {estudianteId, fecha};
}

/// Calificación de una competencia en un periodo, con la escala del MINEDU.
class Notas extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get estudianteId =>
      integer().references(Estudiantes, #id, onDelete: KeyAction.cascade)();
  IntColumn get periodo => integer()(); // 1..4 (bimestre) o 1..3 (trimestre)
  TextColumn get competencia => text()();
  TextColumn get nota => text()(); // AD, A, B, C
}

/// Columna del registro auxiliar de un curso en un periodo. Tipo 'nota' se
/// llena a mano con su escala; 'calculada' (promedios) se configurará después.
class RegistroColumnas extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get cursoId =>
      integer().references(Cursos, #id, onDelete: KeyAction.cascade)();
  IntColumn get periodo => integer()(); // posición del periodo, desde 1
  IntColumn get orden => integer()();
  TextColumn get codigo => text()(); // F1, T1, Prom.
  TextColumn get tema => text().nullable()();
  TextColumn get fecha => text().nullable()(); // yyyy-MM-dd
  TextColumn get tipo => text().withDefault(const Constant('nota'))();
  TextColumn get escala => text().nullable()(); // id de la escala
  BoolColumn get enEquipo => boolean().withDefault(const Constant(false))();

  /// Qué equipos usa una columna en equipo (id del grupo de equipos del curso).
  IntColumn get grupo => integer().nullable()();

  /// Queda fija a la derecha al deslizar (solo una por curso y periodo).
  BoolColumn get fijada => boolean().withDefault(const Constant(false))();
}

/// Nota de un estudiante en una columna: '17', '15.5', 'AD', 'Logrado'...
class RegistroNotas extends Table {
  IntColumn get columnaId => integer().references(
    RegistroColumnas,
    #id,
    onDelete: KeyAction.cascade,
  )();
  IntColumn get estudianteId =>
      integer().references(Estudiantes, #id, onDelete: KeyAction.cascade)();
  TextColumn get valor => text()();

  @override
  Set<Column> get primaryKey => {columnaId, estudianteId};
}

/// Conducta anotada en clase: positiva o por mejorar.
class Conductas extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get estudianteId =>
      integer().references(Estudiantes, #id, onDelete: KeyAction.cascade)();
  TextColumn get fecha => text()(); // yyyy-MM-dd
  BoolColumn get positiva => boolean()();
  TextColumn get motivo => text()();
}

/// Fechas del calendario del docente (entregas, reuniones, cumpleaños...).
class Eventos extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get fecha => text()(); // yyyy-MM-dd
  TextColumn get hora => text().nullable()(); // null = todo el día
  TextColumn get titulo => text()();
  TextColumn get etiqueta => text().nullable()();
  TextColumn get tipo =>
      text().withDefault(const Constant('tarea'))(); // tarea, cumple, reunion…
  /// Minutos antes para avisar (0 = a la hora); null = sin aviso.
  IntColumn get recordar => integer().nullable()();

  /// null = una vez · semanal · mensual · anual.
  TextColumn get repetir => text().nullable()();
  IntColumn get cursoId => integer().nullable()();
  TextColumn get detalle => text().nullable()();

  /// Colegio del evento; null = para todos (p. ej. un feriado nacional).
  IntColumn get colegioId => integer().nullable()();
}

/// Lista rápida de cosas por hacer (Mi diario).
@DataClassName('Pendiente')
class Pendientes extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get texto => text()();
  BoolColumn get hecho => boolean().withDefault(const Constant(false))();
  TextColumn get vence => text().nullable()(); // yyyy-MM-dd
  IntColumn get cursoId => integer().nullable()();
  IntColumn get estudianteId => integer().nullable()();
  DateTimeColumn get creado => dateTime().withDefault(currentDateAndTime)();
}

/// Anecdotario: lo que pasó con un estudiante. También guarda las reuniones
/// con padres (categoria = 'reunion', con apoderado, acuerdos y seguimiento).
@DataClassName('Anecdota')
class Anecdotas extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get estudianteId =>
      integer().references(Estudiantes, #id, onDelete: KeyAction.cascade)();
  TextColumn get fecha => text()(); // yyyy-MM-dd
  TextColumn get tipo => text().withDefault(
    const Constant('neutro'),
  )(); // positivo, negativo, neutro
  TextColumn get categoria => text().withDefault(const Constant('otro'))();
  TextColumn get texto => text()();
  BlobColumn get foto => blob().nullable()();
  TextColumn get apoderado => text().nullable()();
  TextColumn get acuerdos => text().nullable()();
  TextColumn get seguimiento => text().nullable()(); // yyyy-MM-dd
}

/// Diario de clase: qué se trabajó en una sesión de un curso.
@DataClassName('ClaseDiario')
class ClasesDiario extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get cursoId =>
      integer().references(Cursos, #id, onDelete: KeyAction.cascade)();
  TextColumn get fecha => text()(); // yyyy-MM-dd
  TextColumn get trabajado => text()();
  TextColumn get falta => text().nullable()();
  TextColumn get material => text().nullable()();
}

/// Bloques del horario semanal: un curso en un día y rango de horas.
class Horarios extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get cursoId =>
      integer().references(Cursos, #id, onDelete: KeyAction.cascade)();
  IntColumn get dia => integer()(); // 1 = lunes ... 7 = domingo
  TextColumn get inicio => text()(); // HH:mm
  TextColumn get fin => text()(); // HH:mm
}

/// Horas de clase y recreos de cada colegio, en orden. Cada colegio maneja su
/// propio horario, así que las filas de la tabla salen de aquí.
class Franjas extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get colegioId =>
      integer().references(Colegios, #id, onDelete: KeyAction.cascade)();
  TextColumn get inicio => text()(); // HH:mm
  TextColumn get fin => text()(); // HH:mm
  BoolColumn get recreo => boolean().withDefault(const Constant(false))();
}

/// Unidad o experiencia de aprendizaje de un curso en un periodo del año.
@DataClassName('Unidad')
class Unidades extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get cursoId =>
      integer().references(Cursos, #id, onDelete: KeyAction.cascade)();
  IntColumn get anio => integer()();
  IntColumn get periodo => integer()(); // posición del periodo, desde 1
  IntColumn get orden => integer()();
  TextColumn get titulo => text()();
  TextColumn get desde => text().nullable()(); // yyyy-MM-dd
  TextColumn get hasta => text().nullable()(); // yyyy-MM-dd

  /// Ids de competencias del CNEB separados por coma.
  TextColumn get competencias => text().withDefault(const Constant(''))();
  TextColumn get situacion => text().nullable()();
  TextColumn get temas => text().nullable()();
  TextColumn get producto => text().nullable()();

  /// Enfoques transversales separados por «|».
  TextColumn get enfoques => text().withDefault(const Constant(''))();

  /// Propósitos de aprendizaje en JSON (ver planificacion.dart).
  TextColumn get propositos => text().nullable()();
  TextColumn get materiales => text().nullable()();
}

/// Sesión de aprendizaje de una unidad.
@DataClassName('Sesion')
class Sesiones extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get unidadId =>
      integer().references(Unidades, #id, onDelete: KeyAction.cascade)();
  IntColumn get orden => integer()();
  TextColumn get titulo => text()();
  TextColumn get fecha => text().nullable()(); // yyyy-MM-dd
  TextColumn get hora => text().nullable()(); // HH:mm, inicio de la clase
  TextColumn get competencia => text().nullable()();
  TextColumn get proposito => text().nullable()();

  /// Momentos (colegio público) o actividades (privado: solo [desarrollo]).
  TextColumn get inicio => text().nullable()();
  TextColumn get desarrollo => text().nullable()();
  TextColumn get cierre => text().nullable()();
  IntColumn get minInicio => integer().nullable()();
  IntColumn get minDesarrollo => integer().nullable()();
  IntColumn get minCierre => integer().nullable()();
  TextColumn get materiales => text().nullable()();
  TextColumn get tarea => text().nullable()();
  BoolColumn get hecha => boolean().withDefault(const Constant(false))();

  /// Columna del registro creada desde la sesión.
  IntColumn get columnaId => integer().nullable()();
}

final _azar = Random.secure();

/// Contraseña inicial fácil de dictar: dos letras y cuatro cifras, sin las
/// que se confunden (I, O, 0, 1).
String nuevaClave() {
  const letras = 'ABCDEFGHJKLMNPQRSTUVWXYZ';
  String l() => letras[_azar.nextInt(letras.length)];
  return '${l()}${l()}-${2000 + _azar.nextInt(8000)}'.replaceAllMapped(
    RegExp(r'[01]'),
    (_) => '${2 + _azar.nextInt(8)}',
  );
}

class IndicadoresCurso {
  final int presentes;
  final int registros;
  final int enC;
  final List<Horario> horario;
  const IndicadoresCurso({
    required this.presentes,
    required this.registros,
    required this.enC,
    required this.horario,
  });

  int? get pctAsistencia =>
      registros == 0 ? null : (presentes * 100 / registros).round();

  /// Próxima clase a partir de [ahora] (hoy si aún no termina).
  ({DateTime dia, Horario bloque})? proximaClase(DateTime ahora) {
    if (horario.isEmpty) return null;
    final hora =
        '${ahora.hour.toString().padLeft(2, '0')}:${ahora.minute.toString().padLeft(2, '0')}';
    for (var i = 0; i < 7; i++) {
      final dia = ahora.add(Duration(days: i));
      final delDia = horario.where((h) => h.dia == dia.weekday).toList()
        ..sort((a, b) => a.inicio.compareTo(b.inicio));
      for (final h in delDia) {
        if (i > 0 || h.fin.compareTo(hora) > 0) return (dia: dia, bloque: h);
      }
    }
    return null;
  }
}

class CursoConColegio {
  final Curso curso;
  final Colegio colegio;
  final int totalEstudiantes;
  CursoConColegio(this.curso, this.colegio, this.totalEstudiantes);
}

@DriftDatabase(
  tables: [
    Ajustes,
    Colegios,
    Cursos,
    Estudiantes,
    Asistencias,
    Notas,
    Eventos,
    Horarios,
    Franjas,
    RegistroColumnas,
    RegistroNotas,
    Conductas,
    Pendientes,
    Anecdotas,
    ClasesDiario,
    Unidades,
    Sesiones,
  ],
)
class KipuDb extends _$KipuDb {
  KipuDb([QueryExecutor? executor]) : super(executor ?? _abrir());

  @override
  int get schemaVersion => 15;

  // Las versiones se suben en orden, pero una tabla creada en un paso ya trae
  // las columnas de pasos siguientes (desde APK muy antiguos). Por eso solo se
  // crea o agrega lo que aún no existe.
  Future<void> _tabla(Migrator m, TableInfo t) async {
    final filas = await customSelect(
      "SELECT name FROM sqlite_master WHERE type = 'table' AND name = ?",
      variables: [Variable.withString(t.actualTableName)],
    ).get();
    if (filas.isEmpty) await m.createTable(t);
  }

  Future<void> _columna(Migrator m, TableInfo t, GeneratedColumn c) async {
    final filas = await customSelect(
      'PRAGMA table_info("${t.actualTableName}")',
    ).get();
    if (filas.any((f) => f.read<String>('name') == c.name)) return;
    await m.addColumn(t, c);
  }

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onUpgrade: (m, from, to) async {
      if (from < 2) await _tabla(m, asistencias);
      if (from < 3) {
        await _tabla(m, notas);
        await _tabla(m, eventos);
      }
      if (from < 4) await _tabla(m, horarios);
      if (from < 5) await _columna(m, colegios, colegios.color);
      if (from < 6) await _columna(m, colegios, colegios.pais);
      if (from < 7) {
        await _columna(m, estudiantes, estudiantes.foto);
        await _tabla(m, registroColumnas);
        await _tabla(m, registroNotas);
        await _tabla(m, conductas);
      }
      if (from < 8) {
        await _columna(m, estudiantes, estudiantes.desde);
        await _columna(m, estudiantes, estudiantes.hasta);
      }
      if (from < 10) {
        await _columna(m, asistencias, asistencias.motivo);
        await _columna(m, asistencias, asistencias.nota);
      }
      if (from < 11) await _tabla(m, franjas);
      if (from < 12) {
        await _columna(m, eventos, eventos.recordar);
        await _columna(m, eventos, eventos.repetir);
        await _columna(m, eventos, eventos.cursoId);
        await _columna(m, eventos, eventos.detalle);
        await _tabla(m, pendientes);
        await _tabla(m, anecdotas);
        await _tabla(m, clasesDiario);
      }
      if (from < 13) await _columna(m, eventos, eventos.colegioId);
      if (from < 14) {
        await _tabla(m, unidades);
        await _tabla(m, sesiones);
      }
      if (from < 15) await _columna(m, cursos, cursos.anio);
      if (from < 9) {
        await _columna(m, cursos, cursos.tutor);
        await _columna(m, cursos, cursos.tutorCelular);
        await _columna(m, registroColumnas, registroColumnas.grupo);
        for (final c in [
          estudiantes.parentesco,
          estudiantes.apoderado2,
          estudiantes.parentesco2,
          estudiantes.telefono2,
          estudiantes.nacimiento,
          estudiantes.observaciones,
          estudiantes.codigo,
          estudiantes.clave,
        ]) {
          await _columna(m, estudiantes, c);
        }
      }
    },
    beforeOpen: (details) async {
      await customStatement('PRAGMA foreign_keys = ON');
      await ponerAnioACursos();
      await completarAccesos();
      await limpiarAjustesHuerfanos();
    },
  );

  static QueryExecutor _abrir() => driftDatabase(
    name: 'kipu',
    web: DriftWebOptions(
      sqlite3Wasm: Uri.parse('sqlite3.wasm'),
      driftWorker: Uri.parse('drift_worker.js'),
    ),
  );

  // Año escolar

  /// El año que se está viendo: el elegido o, si no hay, el de los cursos más
  /// recientes. Así, el 1 de enero nadie pierde de vista sus cursos.
  static const _sqlAnio =
      "COALESCE((SELECT CAST(valor AS INTEGER) FROM ajustes WHERE clave = 'anio_activo' "
      'AND CAST(valor AS INTEGER) > 2000), (SELECT MAX(anio) FROM cursos))';

  Expression<int> get anioVisible =>
      CustomExpression<int>(_sqlAnio, watchedTables: [ajustes, cursos]);

  /// Año activo y años que tienen cursos, del más nuevo al más antiguo.
  Stream<({int activo, List<int> anios})> verAnios() =>
      customSelect(
        'SELECT $_sqlAnio AS activo, (SELECT GROUP_CONCAT(anio) FROM '
        '(SELECT DISTINCT anio FROM cursos WHERE anio IS NOT NULL)) AS anios',
        readsFrom: {ajustes, cursos},
      ).watchSingle().map(
        (f) => (
          activo: f.read<int?>('activo') ?? DateTime.now().year,
          anios: [
            for (final a in (f.read<String?>('anios') ?? '').split(','))
              ?int.tryParse(a),
          ]..sort((a, b) => b - a),
        ),
      );

  /// Los cursos de antes no tenían año (tampoco los de copias antiguas): van
  /// todos al que se estaba usando, para que no desaparezca ninguno.
  Future<void> ponerAnioACursos() => customUpdate(
    'UPDATE cursos SET anio = COALESCE($_sqlAnio, '
    "(SELECT CAST(strftime('%Y', MAX(creado), 'unixepoch', 'localtime') AS INTEGER) FROM cursos)) "
    'WHERE anio IS NULL',
    updates: {cursos},
  );

  // Ajustes

  Stream<String?> verAjuste(String clave) =>
      (select(ajustes)..where((a) => a.clave.equals(clave)))
          .watchSingleOrNull()
          .map((a) => a?.valor);

  Future<String?> leerAjuste(String clave) async => (await (select(
    ajustes,
  )..where((a) => a.clave.equals(clave))).getSingleOrNull())?.valor;

  Future<void> guardarAjuste(String clave, String valor) => into(
    ajustes,
  ).insertOnConflictUpdate(AjustesCompanion.insert(clave: clave, valor: valor));

  // Colegios

  Stream<List<Colegio>> verColegios() =>
      (select(colegios)..orderBy([(c) => OrderingTerm.asc(c.nombre)])).watch();

  Future<int> crearColegio(
    String nombre,
    String? lugar, {
    int? color,
    String pais = 'PE',
  }) => into(colegios).insert(
    ColegiosCompanion.insert(
      nombre: nombre,
      lugar: Value(lugar),
      color: Value(color),
      pais: Value(pais),
    ),
  );

  Future<void> editarColegio(
    int id,
    String nombre,
    String? lugar, {
    int? color,
    String pais = 'PE',
  }) => (update(colegios)..where((c) => c.id.equals(id))).write(
    ColegiosCompanion(
      nombre: Value(nombre),
      lugar: Value(lugar),
      color: Value(color),
      pais: Value(pais),
    ),
  );

  Future<void> borrarColegio(int id) => transaction(() async {
    await (delete(colegios)..where((c) => c.id.equals(id))).go();
    await limpiarAjustesHuerfanos();
  });

  /// Ajustes ligados a una columna del registro o a un colegio, con el
  /// prefijo de su clave y la tabla del id que lleva al final.
  static const _ajustesLigados = {
    'columna_cfg_': 'registro_columnas',
    'nota_coment_': 'registro_columnas',
    'calculo_manual_': 'registro_columnas',
    'instrumento_col_': 'registro_columnas',
    'instrumento_marcas_': 'registro_columnas',
    'gestion_colegio_': 'colegios',
    'dias_trabajo_': 'colegios',
    'oficial_colegio_': 'colegios',
    'registro_modelo_': 'cursos',
    'conclusiones_cneb_': 'cursos',
    'refuerzo_curso_': 'cursos',
    'aviso_familias_': 'cursos',
    'avisados_curso_': 'cursos',
    'reunion_datos_': 'anecdotas',
  };

  /// Borra los ajustes de columnas o colegios que ya no existen (por ejemplo,
  /// al borrar un curso se van sus columnas, pero no estas filas).
  Future<void> limpiarAjustesHuerfanos() async {
    final vivos = <String, Set<int>>{};
    for (final t in _ajustesLigados.values.toSet()) {
      vivos[t] = {
        for (final f in await customSelect('SELECT id FROM "$t"').get())
          f.read<int>('id'),
      };
    }
    final borrar = <String>[];
    for (final MapEntry(key: prefijo, value: tabla)
        in _ajustesLigados.entries) {
      final filas = await (select(
        ajustes,
      )..where((a) => a.clave.like('$prefijo%'))).get();
      for (final a in filas) {
        final id = int.tryParse(a.clave.substring(prefijo.length));
        if (id != null && !vivos[tabla]!.contains(id)) borrar.add(a.clave);
      }
    }
    if (borrar.isEmpty) return;
    await (delete(ajustes)..where((a) => a.clave.isIn(borrar))).go();
  }

  // Cursos

  Stream<List<CursoConColegio>> verCursos() {
    final total = estudiantes.id.count();
    final q =
        select(cursos).join([
            innerJoin(colegios, colegios.id.equalsExp(cursos.colegioId)),
            leftOuterJoin(
              estudiantes,
              estudiantes.cursoId.equalsExp(cursos.id),
            ),
          ])
          ..where(cursos.anio.equalsExp(anioVisible))
          ..addColumns([total])
          ..groupBy([cursos.id])
          ..orderBy([
            OrderingTerm.asc(colegios.nombre),
            OrderingTerm.asc(cursos.nivel),
            OrderingTerm.asc(cursos.grado),
            OrderingTerm.asc(cursos.seccion),
          ]);
    return q.watch().map(
      (filas) => filas
          .map(
            (f) => CursoConColegio(
              f.readTable(cursos),
              f.readTable(colegios),
              f.read(total) ?? 0,
            ),
          )
          .toList(),
    );
  }

  /// Sin año, el curso va al que se está viendo.
  Future<int> crearCurso(CursosCompanion c) async => into(cursos).insert(
    c.anio.present
        ? c
        : c.copyWith(anio: Value((await verAnios().first).activo)),
  );

  /// Datos rápidos de cada curso para sus tarjetas: % de asistencia,
  /// alumnos con C en el último periodo y sus bloques de horario.
  Stream<Map<int, IndicadoresCurso>> verIndicadoresCursos() {
    // La asistencia se cuenta en una sola pasada para todos los cursos.
    final q = customSelect(
      'SELECT c.id AS id, COALESCE(a.p, 0) AS p, COALESCE(a.tot, 0) AS tot, '
      '(SELECT COUNT(DISTINCT n.estudiante_id) FROM notas n JOIN estudiantes e ON e.id = n.estudiante_id '
      " WHERE e.curso_id = c.id AND (n.nota = 'C' OR "
      // Nivel de logro de 0 a 20: en inicio es menos de 11.
      "  (n.nota GLOB '[0-9]*' AND CAST(n.nota AS REAL) < 11)) AND n.periodo = "
      '  (SELECT MAX(n2.periodo) FROM notas n2 JOIN estudiantes e2 ON e2.id = n2.estudiante_id '
      '   WHERE e2.curso_id = c.id)) AS enc '
      'FROM cursos c LEFT JOIN ('
      " SELECT e.curso_id AS cid, SUM(a.estado = 'P') AS p, COUNT(*) AS tot "
      ' FROM asistencias a JOIN estudiantes e ON e.id = a.estudiante_id '
      ' GROUP BY e.curso_id) a ON a.cid = c.id',
      readsFrom: {cursos, estudiantes, asistencias, notas, horarios},
    ).watch();
    return q.asyncMap((filas) async {
      final porCurso = <int, List<Horario>>{};
      for (final h in await select(horarios).get()) {
        (porCurso[h.cursoId] ??= []).add(h);
      }
      return {
        for (final f in filas)
          f.read<int>('id'): IndicadoresCurso(
            presentes: f.read<int>('p'),
            registros: f.read<int>('tot'),
            enC: f.read<int>('enc'),
            horario: porCurso[f.read<int>('id')] ?? const [],
          ),
      };
    });
  }

  Future<void> borrarCurso(int id) => transaction(() async {
    await (delete(cursos)..where((c) => c.id.equals(id))).go();
    await limpiarAjustesHuerfanos();
  });

  // Estudiantes

  Stream<List<Estudiante>> verEstudiantes(int cursoId) =>
      (select(estudiantes)
            ..where((e) => e.cursoId.equals(cursoId))
            ..orderBy([
              (e) => OrderingTerm.asc(e.apellidos),
              (e) => OrderingTerm.asc(e.nombres),
            ]))
          .watch();

  /// Guarda el estudiante. Si es nuevo y no trae ID o contraseña, se los
  /// genera para la app de estudio.
  Future<int> guardarEstudiante(EstudiantesCompanion e) async {
    if (!e.id.present) {
      final codigo = e.codigo.present ? e.codigo.value : null;
      e = e.copyWith(
        codigo: Value(codigo ?? await nuevoCodigo()),
        clave: e.clave.present && e.clave.value != null
            ? e.clave
            : Value(nuevaClave()),
      );
    }
    return into(estudiantes).insertOnConflictUpdate(e);
  }

  /// ID de 6 cifras que ningún otro estudiante tiene.
  Future<String> nuevoCodigo({Set<String> ocupados = const {}}) async {
    final usados = {
      ...ocupados,
      for (final f
          in await (selectOnly(estudiantes)
                ..addColumns([estudiantes.codigo])
                ..where(estudiantes.codigo.isNotNull()))
              .get())
        f.read(estudiantes.codigo)!,
    };
    while (true) {
      final c = '${100000 + _azar.nextInt(900000)}';
      if (!usados.contains(c)) return c;
    }
  }

  /// ¿Otro estudiante ya usa este ID?
  Future<bool> codigoOcupado(String codigo, {int? salvo}) async {
    final q = select(estudiantes)..where((e) => e.codigo.equals(codigo));
    if (salvo != null) q.where((e) => e.id.equals(salvo).not());
    return (await q.get()).isNotEmpty;
  }

  /// Da ID y contraseña a los estudiantes que aún no los tienen.
  Future<void> completarAccesos() async {
    final faltan = await (select(
      estudiantes,
    )..where((e) => e.codigo.isNull() | e.clave.isNull())).get();
    if (faltan.isEmpty) return;
    final nuevos = <String>{};
    for (final e in faltan) {
      final codigo = e.codigo ?? await nuevoCodigo(ocupados: nuevos);
      nuevos.add(codigo);
      await (update(estudiantes)..where((x) => x.id.equals(e.id))).write(
        EstudiantesCompanion(
          codigo: Value(codigo),
          clave: Value(e.clave ?? nuevaClave()),
        ),
      );
    }
  }

  /// Guarda el tutor/a en todos los cursos de la misma sección.
  Future<void> guardarTutor(Curso c, String? tutor, String? celular) =>
      (update(cursos)..where(
            (x) =>
                x.colegioId.equals(c.colegioId) &
                x.nivel.equals(c.nivel) &
                x.grado.equals(c.grado) &
                x.seccion.equals(c.seccion) &
                x.anio.equalsNullable(c.anio),
          ))
          .write(
            CursosCompanion(tutor: Value(tutor), tutorCelular: Value(celular)),
          );

  Stream<Curso> verCurso(int id) =>
      (select(cursos)..where((c) => c.id.equals(id))).watchSingle();

  Future<void> borrarEstudiante(int id) =>
      (delete(estudiantes)..where((e) => e.id.equals(id))).go();

  // Asistencia

  /// Estado de cada estudiante del curso en la fecha dada (null si no se marcó).
  Stream<Map<int, String>> verAsistencia(int cursoId, String fecha) {
    final q =
        select(asistencias).join([
          innerJoin(
            estudiantes,
            estudiantes.id.equalsExp(asistencias.estudianteId),
          ),
        ])..where(
          estudiantes.cursoId.equals(cursoId) & asistencias.fecha.equals(fecha),
        );
    return q.watch().map(
      (filas) => {
        for (final f in filas)
          f.readTable(asistencias).estudianteId: f
              .readTable(asistencias)
              .estado,
      },
    );
  }

  Future<void> marcarAsistencia(
    int estudianteId,
    String fecha,
    String? estado,
  ) {
    if (estado == null) {
      return (delete(asistencias)..where(
            (a) => a.estudianteId.equals(estudianteId) & a.fecha.equals(fecha),
          ))
          .go();
    }
    // Cambiar el estado no borra la nota que ya tenía.
    return into(asistencias).insert(
      AsistenciasCompanion.insert(
        estudianteId: estudianteId,
        fecha: fecha,
        estado: estado,
      ),
      onConflict: DoUpdate((_) => AsistenciasCompanion(estado: Value(estado))),
    );
  }

  /// Estado, motivo y nota de una asistencia, de una vez.
  Future<void> guardarAsistencia(
    int estudianteId,
    String fecha,
    String estado, {
    String? motivo,
    String? nota,
  }) => into(asistencias).insertOnConflictUpdate(
    AsistenciasCompanion.insert(
      estudianteId: estudianteId,
      fecha: fecha,
      estado: estado,
      motivo: Value(motivo),
      nota: Value(nota),
    ),
  );

  /// Asistencias del curso en un día, con su nota: {estudianteId: fila}.
  Stream<Map<int, Asistencia>> verAsistenciaDelDia(int cursoId, String fecha) =>
      verAsistenciaCurso(
        cursoId,
        fecha,
        fecha,
      ).map((l) => {for (final a in l) a.estudianteId: a});

  /// Todas las asistencias del curso entre dos fechas (incluidas).
  Stream<List<Asistencia>> verAsistenciaCurso(
    int cursoId,
    String desde,
    String hasta,
  ) {
    final q =
        select(asistencias).join([
          innerJoin(
            estudiantes,
            estudiantes.id.equalsExp(asistencias.estudianteId),
          ),
        ])..where(
          estudiantes.cursoId.equals(cursoId) &
              asistencias.fecha.isBetweenValues(desde, hasta),
        );
    return q.watch().map((f) => [for (final r in f) r.readTable(asistencias)]);
  }

  Future<void> marcarTodos(
    List<int> estudianteIds,
    String fecha,
    String estado,
  ) => batch(
    (b) => b.insertAll(
      asistencias,
      [
        for (final id in estudianteIds)
          AsistenciasCompanion.insert(
            estudianteId: id,
            fecha: fecha,
            estado: estado,
          ),
      ],
      onConflict: DoUpdate((_) => AsistenciasCompanion(estado: Value(estado))),
    ),
  );

  // Notas y estadística

  /// Conteo de estados de asistencia por fecha entre dos días.
  Stream<Map<String, Map<String, int>>> verAsistenciaRango(
    String desde,
    String hasta,
  ) {
    final total = asistencias.estudianteId.count();
    final q = selectOnly(asistencias)
      ..addColumns([asistencias.fecha, asistencias.estado, total])
      ..where(asistencias.fecha.isBetweenValues(desde, hasta))
      ..groupBy([asistencias.fecha, asistencias.estado]);
    return q.watch().map((filas) {
      final r = <String, Map<String, int>>{};
      for (final f in filas) {
        final fecha = f.read(asistencias.fecha)!;
        final estado = f.read(asistencias.estado)!;
        (r[fecha] ??= <String, int>{})[estado] = f.read(total) ?? 0;
      }
      return r;
    });
  }

  // Horario

  /// Avisa cada vez que cambia alguna de [tablas]. Los nombres van en la
  /// consulta porque drift comparte los avisos de dos consultas con el mismo
  /// texto aunque miren tablas distintas, y una pantalla no se actualizaba.
  Stream<void> alCambiar(Set<ResultSetImplementation> tablas) {
    final nombres = [for (final t in tablas) t.entityName]..sort();
    return customSelect(
      'SELECT 1 /* ${nombres.join(' ')} */',
      readsFrom: tablas,
    ).watch();
  }

  /// Avisa al cambiar las clases o el año que se está viendo.
  Stream<void> _alCambiarHorario() => customSelect(
    'SELECT $_sqlAnio AS anio, (SELECT COUNT(*) FROM horarios) AS n',
    readsFrom: {horarios, cursos, ajustes},
  ).watch();

  Stream<List<(Horario, CursoConColegio)>> verClasesDelDia(int dia) =>
      _alCambiarHorario().asyncMap((_) async {
        final lista =
            await (select(horarios)
                  ..where((h) => h.dia.equals(dia))
                  ..orderBy([(h) => OrderingTerm.asc(h.inicio)]))
                .get();
        final cursos = await verCursos().first;
        return [
          for (final h in lista)
            for (final c in cursos.where((c) => c.curso.id == h.cursoId))
              (h, c),
        ];
      });

  /// Todas las clases de la semana, con su curso y colegio.
  Stream<List<(Horario, CursoConColegio)>> verHorario() =>
      _alCambiarHorario().asyncMap((_) async {
        final lista =
            await (select(horarios)..orderBy([
                  (h) => OrderingTerm.asc(h.dia),
                  (h) => OrderingTerm.asc(h.inicio),
                ]))
                .get();
        final cursos = {for (final c in await verCursos().first) c.curso.id: c};
        return [
          for (final h in lista)
            if (cursos[h.cursoId] case final c?) (h, c),
        ];
      });

  Stream<List<Franja>> verFranjas() =>
      (select(franjas)..orderBy([(f) => OrderingTerm.asc(f.inicio)])).watch();

  /// Pone [cursoId] en un día y hora. Si ya había una clase del mismo colegio
  /// a esa hora, la reemplaza.
  Future<void> ponerClase(
    int cursoId,
    int dia,
    String inicio,
    String fin, {
    int? reemplaza,
  }) => transaction(() async {
    final curso = await (select(
      cursos,
    )..where((c) => c.id.equals(cursoId))).getSingle();
    final delColegio = selectOnly(cursos)
      ..addColumns([cursos.id])
      ..where(
        cursos.colegioId.equals(curso.colegioId) &
            cursos.anio.equalsNullable(curso.anio),
      );
    await (delete(horarios)..where(
          (h) =>
              h.dia.equals(dia) &
              h.inicio.equals(inicio) &
              h.cursoId.isInQuery(delColegio),
        ))
        .go();
    if (reemplaza != null) {
      await (delete(horarios)..where((h) => h.id.equals(reemplaza))).go();
    }
    await into(horarios).insert(
      HorariosCompanion.insert(
        cursoId: cursoId,
        dia: dia,
        inicio: inicio,
        fin: fin,
      ),
    );
  });

  Future<void> quitarClase(int id) =>
      (delete(horarios)..where((h) => h.id.equals(id))).go();

  /// Guarda las horas y recreos de un colegio. [cambios] lleva, para cada hora
  /// de clase que ya existía, su nueva hora (o null si se quitó), y mueve o
  /// borra las clases que estaban en ella.
  Future<void> guardarFranjas(
    int colegioId,
    List<({String inicio, String fin, bool recreo})> nuevas,
    Map<String, ({String inicio, String fin})?> cambios,
  ) => transaction(() async {
    await (delete(franjas)..where((f) => f.colegioId.equals(colegioId))).go();
    await batch(
      (b) => b.insertAll(franjas, [
        for (final f in nuevas)
          FranjasCompanion.insert(
            colegioId: colegioId,
            inicio: f.inicio,
            fin: f.fin,
            recreo: Value(f.recreo),
          ),
      ]),
    );
    final delColegio = selectOnly(cursos)
      ..addColumns([cursos.id])
      ..where(cursos.colegioId.equals(colegioId));
    final clases = await (select(
      horarios,
    )..where((h) => h.cursoId.isInQuery(delColegio))).get();
    for (final h in clases) {
      if (!cambios.containsKey(h.inicio)) continue;
      final a = cambios[h.inicio];
      if (a == null) {
        await (delete(horarios)..where((x) => x.id.equals(h.id))).go();
      } else if (a.inicio != h.inicio || a.fin != h.fin) {
        await (update(horarios)..where((x) => x.id.equals(h.id))).write(
          HorariosCompanion(inicio: Value(a.inicio), fin: Value(a.fin)),
        );
      }
    }
  });

  // Eventos

  /// Eventos del día y, al inicio, los cumpleaños de los estudiantes (salen
  /// solos de su fecha de nacimiento, cada año).
  Stream<List<Evento>> verEventos(String fecha) {
    return alCambiar({eventos, estudiantes, cursos}).asyncMap((_) async {
      final cumples = await _cumpleanos(fecha.substring(5));
      return [
        for (final (e, c) in cumples)
          Evento(
            id: -e.id,
            fecha: fecha,
            titulo:
                '${e.apellidos.split(' ').first} ${e.nombres.split(' ').first}',
            etiqueta: '${c.grado} ${c.seccion} · ${c.nombre}',
            tipo: 'cumple',
            colegioId: c.colegioId,
          ),
        ...(await (select(eventos)
                  ..where(
                    (e) =>
                        e.fecha.equals(fecha) |
                        (e.repetir.isNotNull() &
                            e.fecha.isSmallerOrEqualValue(fecha)),
                  )
                  ..orderBy([(e) => OrderingTerm.asc(e.hora)]))
                .get())
            .where((e) => ocurreEl(e.fecha, e.repetir, fecha)),
      ];
    });
  }

  Future<List<(Estudiante, Curso)>> _cumpleanos(String mesDia) async {
    final q =
        select(estudiantes)
            .join([innerJoin(cursos, cursos.id.equalsExp(estudiantes.cursoId))])
          ..where(
            estudiantes.nacimiento.like('%-$mesDia') &
                estudiantes.hasta.isNull() &
                cursos.anio.equalsExp(anioVisible),
          );
    return [
      for (final r in await q.get())
        (r.readTable(estudiantes), r.readTable(cursos)),
    ];
  }

  Stream<Set<String>> verFechasConEventos(
    String desde,
    String hasta,
  ) => alCambiar({eventos, estudiantes}).asyncMap((_) async {
    final fechas = {
      for (final r
          in await (selectOnly(eventos, distinct: true)
                ..addColumns([eventos.fecha])
                ..where(eventos.fecha.isBetweenValues(desde, hasta)))
              .get())
        r.read(eventos.fecha)!,
    };
    // Los que se repiten (cada semana, mes o año).
    final repetidos =
        await (select(eventos)..where(
              (e) =>
                  e.repetir.isNotNull() & e.fecha.isSmallerOrEqualValue(hasta),
            ))
            .get();
    final cumples = {
      for (final r
          in await (selectOnly(estudiantes).join([
                  innerJoin(
                    cursos,
                    cursos.id.equalsExp(estudiantes.cursoId),
                    useColumns: false,
                  ),
                ])
                ..addColumns([estudiantes.nacimiento])
                ..where(
                  estudiantes.nacimiento.isNotNull() &
                      estudiantes.hasta.isNull() &
                      cursos.anio.equalsExp(anioVisible),
                ))
              .get())
        r.read(estudiantes.nacimiento)!.substring(5),
    };
    for (
      var d = DateTime.parse(desde);
      !d.isAfter(DateTime.parse(hasta));
      d = d.add(const Duration(days: 1))
    ) {
      final k =
          '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
      if (cumples.contains(k.substring(5))) fechas.add(k);
      if (repetidos.any((e) => ocurreEl(e.fecha, e.repetir, k))) {
        fechas.add(k);
      }
    }
    return fechas;
  });

  // Búsqueda

  Future<List<(Estudiante, CursoConColegio?)>> buscarEstudiantes(
    String texto,
  ) async {
    final t = '%${texto.trim()}%';
    final cursos = await verCursos().first;
    final lista =
        await (select(estudiantes)
              ..where(
                (e) =>
                    (e.apellidos.like(t) | e.nombres.like(t)) &
                    e.cursoId.isIn([for (final c in cursos) c.curso.id]),
              )
              ..orderBy([(e) => OrderingTerm.asc(e.apellidos)])
              ..limit(30))
            .get();
    return [
      for (final e in lista)
        (e, cursos.where((c) => c.curso.id == e.cursoId).firstOrNull),
    ];
  }

  // Registro auxiliar

  Stream<List<RegistroColumna>> verColumnas(int cursoId, int periodo) =>
      (select(registroColumnas)
            ..where(
              (c) => c.cursoId.equals(cursoId) & c.periodo.equals(periodo),
            )
            ..orderBy([(c) => OrderingTerm.asc(c.orden)]))
          .watch();

  /// Notas del periodo: {columnaId: {estudianteId: valor}}.
  Stream<Map<int, Map<int, String>>> verNotasRegistro(
    int cursoId,
    int periodo,
  ) {
    final q =
        select(registroNotas).join([
          innerJoin(
            registroColumnas,
            registroColumnas.id.equalsExp(registroNotas.columnaId),
          ),
        ])..where(
          registroColumnas.cursoId.equals(cursoId) &
              registroColumnas.periodo.equals(periodo),
        );
    return q.watch().map((filas) {
      final r = <int, Map<int, String>>{};
      for (final f in filas) {
        final n = f.readTable(registroNotas);
        (r[n.columnaId] ??= {})[n.estudianteId] = n.valor;
      }
      return r;
    });
  }

  Future<int> crearColumna(RegistroColumnasCompanion c) async {
    final ultimo =
        await (selectOnly(registroColumnas)
              ..addColumns([registroColumnas.orden.max()])
              ..where(
                registroColumnas.cursoId.equals(c.cursoId.value) &
                    registroColumnas.periodo.equals(c.periodo.value),
              ))
            .map((f) => f.read(registroColumnas.orden.max()))
            .getSingle();
    return into(registroColumnas)
        .insert(c.copyWith(orden: Value((ultimo ?? 0) + 1)));
  }

  Future<void> editarColumna(int id, RegistroColumnasCompanion c) =>
      (update(registroColumnas)..where((x) => x.id.equals(id))).write(c);

  /// Borra la columna con sus notas y, si usaba un instrumento de
  /// evaluación, también la copia y las marcas guardadas.
  Future<void> borrarColumna(int id) => transaction(() async {
    await (delete(registroColumnas)..where((x) => x.id.equals(id))).go();
    await (delete(ajustes)..where(
          (a) => a.clave.isIn([
            'instrumento_col_$id',
            'instrumento_marcas_$id',
            'columna_cfg_$id',
            'nota_coment_$id',
            'calculo_manual_$id',
          ]),
        ))
        .go();
  });

  /// Fija una columna a la derecha y suelta la que estaba fijada.
  Future<void> fijarColumna(RegistroColumna col, bool fijar) =>
      transaction(() async {
        await (update(registroColumnas)..where(
              (x) =>
                  x.cursoId.equals(col.cursoId) & x.periodo.equals(col.periodo),
            ))
            .write(const RegistroColumnasCompanion(fijada: Value(false)));
        if (fijar) {
          await editarColumna(
            col.id,
            const RegistroColumnasCompanion(fijada: Value(true)),
          );
        }
      });

  /// Cambia de lugar una columna con su vecina (-1 izquierda, 1 derecha).
  Future<void> moverColumna(List<RegistroColumna> lista, int i, int paso) =>
      transaction(() async {
        final j = i + paso;
        if (j < 0 || j >= lista.length) return;
        await editarColumna(
          lista[i].id,
          RegistroColumnasCompanion(orden: Value(lista[j].orden)),
        );
        await editarColumna(
          lista[j].id,
          RegistroColumnasCompanion(orden: Value(lista[i].orden)),
        );
      });

  Future<void> ponerNota(int columnaId, int estudianteId, String? valor) {
    if (valor == null || valor.isEmpty) {
      return (delete(registroNotas)..where(
            (n) =>
                n.columnaId.equals(columnaId) &
                n.estudianteId.equals(estudianteId),
          ))
          .go();
    }
    return into(registroNotas).insertOnConflictUpdate(
      RegistroNotasCompanion.insert(
        columnaId: columnaId,
        estudianteId: estudianteId,
        valor: valor,
      ),
    );
  }

  /// Saldo de conducta de cada estudiante del curso en una fecha: {id: (+, −)}.
  Stream<Map<int, (int, int)>> verConductaDelDia(int cursoId, String fecha) {
    final q =
        select(conductas).join([
          innerJoin(
            estudiantes,
            estudiantes.id.equalsExp(conductas.estudianteId),
          ),
        ])..where(
          estudiantes.cursoId.equals(cursoId) & conductas.fecha.equals(fecha),
        );
    return q.watch().map((filas) {
      final r = <int, (int, int)>{};
      for (final f in filas) {
        final c = f.readTable(conductas);
        final (p, n) = r[c.estudianteId] ?? (0, 0);
        r[c.estudianteId] = c.positiva ? (p + 1, n) : (p, n + 1);
      }
      return r;
    });
  }

  Stream<List<Conducta>> verConductas(int estudianteId) =>
      (select(conductas)
            ..where((c) => c.estudianteId.equals(estudianteId))
            ..orderBy([(c) => OrderingTerm.desc(c.id)]))
          .watch();

  Future<int> anotarConducta(
    int estudianteId,
    String fecha,
    bool positiva,
    String motivo,
  ) => into(conductas).insert(
    ConductasCompanion.insert(
      estudianteId: estudianteId,
      fecha: fecha,
      positiva: positiva,
      motivo: motivo,
    ),
  );

  Future<void> borrarConducta(int id) =>
      (delete(conductas)..where((c) => c.id.equals(id))).go();

  /// Borra todo (colegios, cursos, estudiantes, asistencia, notas, eventos).
  Future<void> borrarTodo() => transaction(() async {
    await delete(eventos).go();
    await delete(pendientes).go();
    await delete(colegios).go();
    await limpiarAjustesHuerfanos();
  });

  // Resumen para el inicio

  Stream<({int colegios, int cursos, int secciones, int estudiantes})>
  verResumen() {
    final query = customSelect(
      'SELECT '
      '(SELECT COUNT(*) FROM colegios) AS col, '
      '(SELECT COUNT(*) FROM cursos WHERE anio = $_sqlAnio) AS cur, '
      '(SELECT COUNT(DISTINCT colegio_id || nivel || grado || seccion) FROM cursos '
      ' WHERE anio = $_sqlAnio) AS sec, '
      '(SELECT COUNT(*) FROM estudiantes e JOIN cursos c ON c.id = e.curso_id '
      ' WHERE c.anio = $_sqlAnio) AS est',
      readsFrom: {colegios, cursos, estudiantes, ajustes},
    );
    return query.watchSingle().map(
      (r) => (
        colegios: r.read<int>('col'),
        cursos: r.read<int>('cur'),
        secciones: r.read<int>('sec'),
        estudiantes: r.read<int>('est'),
      ),
    );
  }
}
