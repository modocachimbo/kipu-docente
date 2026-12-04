import 'dart:math';

import 'package:drift/drift.dart';
import 'package:intl/intl.dart';

import 'academico.dart';
import 'calculo.dart';
import 'columnas.dart';
import 'columnas_db.dart';
import 'database.dart';
import 'diario_db.dart';
import 'evaluacion_db.dart';
import 'instrumentos.dart';
import 'instrumentos_ejemplos.dart';
import 'paises.dart';

/// Elite School con todo lo que Kipu sabe hacer, para verlo funcionando:
/// promedio con pesos por tipo de evaluación (fijo a la derecha y con letra),
/// competencias del CNEB en cada columna y su nivel calculado, recuperación
/// del examen, bimestres cerrados con candado, rúbricas aplicadas con sus
/// marcas, comentarios en las notas, segundo apoderado, un estudiante
/// retirado, diario de clase, pendientes y avisos que se repiten.
///
/// Se llama después de crear el registro y antes de calcular los promedios.
Future<void> eliteAlMaximo(
  KipuDb db, {
  required int colegioId,
  required List<int> cursos,
  required List<Periodo> periodos,
  required ConfigAcademica config,
  required DateTime hoy,
  required Random azar,
}) async {
  String fecha(DateTime d) => DateFormat('yyyy-MM-dd').format(d);
  final hoyTxt = fecha(hoy);
  final escalas = {for (final e in config.escalas) e.id: e};
  final exposicion = ejemplosInstrumentos.firstWhere(
    (i) => i.id == 'ej-exposicion',
  );
  final informe = ejemplosInstrumentos.firstWhere(
    (i) => i.id == 'ej-informe-lab',
  );
  // Periodo en curso: el último que ya empezó.
  var actual = 1;
  for (var p = 1; p <= periodos.length; p++) {
    if (periodos[p - 1].inicio!.compareTo(hoyTxt) <= 0) actual = p;
  }

  for (final (k, cursoId) in cursos.indexed) {
    final alumnos = await (db.select(
      db.estudiantes,
    )..where((e) => e.cursoId.equals(cursoId))).get();
    if (alumnos.isEmpty) continue;

    // Segundo apoderado para algunos.
    for (final e in alumnos.where((e) => e.id % 3 == 0)) {
      final madre = e.parentesco == 'Padre';
      await (db.update(db.estudiantes)..where((x) => x.id.equals(e.id))).write(
        EstudiantesCompanion(
          apoderado2: Value(
            '${madre ? 'Patricia' : 'Raúl'} ${e.apellidos.split(' ').last[0]}'
            '${e.apellidos.split(' ').last.substring(1).toLowerCase()}',
          ),
          parentesco2: Value(madre ? 'Madre' : 'Padre'),
          telefono2: Value('9${20000000 + azar.nextInt(70000000)}'),
        ),
      );
    }

    // En el primer curso, un estudiante se retiró al empezar el bimestre en
    // curso: ya no aparece en ese registro ni en su asistencia.
    if (k == 0 && actual > 1) {
      final retirado = alumnos.last;
      await (db.update(
        db.estudiantes,
      )..where((x) => x.id.equals(retirado.id))).write(
        EstudiantesCompanion(
          hasta: Value(actual),
          observaciones: const Value(
            'Se trasladó a otro colegio. Su familia pidió la constancia '
            'de notas.',
          ),
        ),
      );
      final cols =
          await (db.select(db.registroColumnas)..where(
                (c) => c.cursoId.equals(cursoId) & c.periodo.equals(actual),
              ))
              .get();
      await (db.delete(db.registroNotas)..where(
            (n) =>
                n.estudianteId.equals(retirado.id) &
                n.columnaId.isIn([for (final c in cols) c.id]),
          ))
          .go();
      await (db.delete(db.asistencias)..where(
            (a) =>
                a.estudianteId.equals(retirado.id) &
                a.fecha.isBiggerOrEqualValue(periodos[actual - 1].inicio!),
          ))
          .go();
    }

    for (var p = 1; p <= actual; p++) {
      await _periodo(
        db,
        cursoId: cursoId,
        periodo: p,
        cerrado: p < actual,
        escalas: escalas,
        exposicion: exposicion,
        informe: informe,
        azar: azar,
      );
    }

    // Diario de clase de las últimas clases del curso.
    final dias = {
      for (final h in await (db.select(
        db.horarios,
      )..where((h) => h.cursoId.equals(cursoId))).get())
        h.dia,
    };
    var hechas = 0;
    for (
      var d = hoy.subtract(const Duration(days: 1));
      hechas < 6 && d.isAfter(hoy.subtract(const Duration(days: 40)));
      d = d.subtract(const Duration(days: 1))
    ) {
      if (!dias.contains(d.weekday)) continue;
      final (trabajado, falta, material) =
          _diario[(hechas + k) % _diario.length];
      await db.guardarClaseDiario(
        ClasesDiarioCompanion.insert(
          cursoId: cursoId,
          fecha: fecha(d),
          trabajado: trabajado,
          falta: Value(falta),
          material: Value(material),
        ),
      );
      hechas++;
    }

    // Pendientes del curso: uno ya hecho, uno vencido y otros por venir.
    final quien = alumnos[azar.nextInt(alumnos.length)];
    for (final (texto, dias, hecho, est) in [
      ('Revisar los informes de laboratorio', -2, false, null),
      ('Subir las notas al SIAGIE', 4, false, null),
      ('Preparar la práctica calificada', 1, true, null),
      ('Llamar a la familia por las tareas que faltan', 2, false, quien.id),
    ]) {
      final id = await db.agregarPendiente(
        texto,
        vence: fecha(hoy.add(Duration(days: dias))),
        cursoId: cursoId,
        estudianteId: est,
      );
      if (hecho) await db.marcarPendiente(id, true);
    }
  }

  // Avisos del colegio que se repiten, con recordatorio.
  for (final e in [
    EventosCompanion.insert(
      fecha: fecha(hoy.subtract(Duration(days: hoy.weekday - 1))),
      hora: const Value('07:30'),
      titulo: 'Reunión de coordinación de Ciencias',
      tipo: const Value('reunion'),
      repetir: const Value('semanal'),
      recordar: const Value(30),
      colegioId: Value(colegioId),
      detalle: const Value(
        'Sala de profesores. Llevar el avance del registro.',
      ),
    ),
    EventosCompanion.insert(
      fecha: fecha(DateTime(hoy.year, hoy.month, 1)),
      titulo: 'Revisión de la carpeta pedagógica',
      repetir: const Value('mensual'),
      recordar: const Value(1440),
      colegioId: Value(colegioId),
    ),
    EventosCompanion.insert(
      fecha: fecha(DateTime(hoy.year - 5, 6, 12)),
      titulo: 'Aniversario de Elite School',
      repetir: const Value('anual'),
      colegioId: Value(colegioId),
    ),
    EventosCompanion.insert(
      fecha: fecha(hoy.add(const Duration(days: 2))),
      hora: const Value('16:00'),
      titulo: 'Taller de laboratorio para padres',
      tipo: const Value('reunion'),
      recordar: const Value(60),
      cursoId: Value(cursos.first),
      colegioId: Value(colegioId),
    ),
  ]) {
    await db.guardarEvento(e);
  }
}

/// Lo que se trabajó, lo que faltó y los materiales.
const _diario = [
  (
    'Repaso de la clase anterior y práctica guiada en parejas.',
    'Faltó corregir la práctica en la pizarra.',
    'Fichas impresas, plumones',
  ),
  (
    'Experimento demostrativo y registro de datos en tablas.',
    null,
    'Kit de laboratorio, guantes',
  ),
  (
    'Exposiciones de los equipos 1 al 4.',
    'Quedan los equipos 5 y 6 para la próxima clase.',
    'Proyector',
  ),
  ('Resolución de problemas del libro, págs. 84-86.', null, 'Libro del MINEDU'),
  (
    'Práctica calificada y revisión de cuadernos.',
    'Tres estudiantes no trajeron cuaderno.',
    null,
  ),
  ('Video corto y organizador gráfico en equipos.', null, 'Video, papelotes'),
];

Future<void> _periodo(
  KipuDb db, {
  required int cursoId,
  required int periodo,
  required bool cerrado,
  required Map<String, Escala> escalas,
  required Instrumento exposicion,
  required Instrumento informe,
  required Random azar,
}) async {
  final cols =
      await (db.select(db.registroColumnas)
            ..where(
              (c) => c.cursoId.equals(cursoId) & c.periodo.equals(periodo),
            )
            ..orderBy([(c) => OrderingTerm.asc(c.orden)]))
          .get();
  if (cols.isEmpty) return;
  final notas = <int, Map<int, String>>{};
  for (final n in await (db.select(
    db.registroNotas,
  )..where((n) => n.columnaId.isIn([for (final c in cols) c.id]))).get()) {
    (notas[n.columnaId] ??= {})[n.estudianteId] = n.valor;
  }
  RegistroColumna? col(String codigo) =>
      cols.where((c) => c.codigo == codigo).firstOrNull;

  // Competencia del CNEB que evalúa cada columna.
  for (final c in cols.where((c) => c.tipo == 'nota')) {
    final comp = switch (prefijoDe(c.codigo)) {
      'T' => 'indaga',
      'EXP' => 'disena',
      _ => 'explica',
    };
    final cfg = await db.leerConfigColumna(c.id);
    await db.guardarConfigColumna(
      c.id,
      cfg.copiar(competencia: comp, bloqueada: cerrado),
    );
  }

  // Rúbricas aplicadas: la exposición en equipo y el informe de laboratorio.
  for (final (codigo, ins) in [('Exp.', exposicion), ('T1', informe)]) {
    final c = col(codigo);
    if (c == null) continue;
    final escala = escalas[c.escala];
    if (escala == null) continue;
    final copia = duplicar(ins);
    await db.vincularInstrumento(c.id, copia);
    final niveles = copia.escala.length;
    final porValor = <String, Marcas>{};
    for (final MapEntry(key: est, value: valor)
        in (notas[c.id] ?? const <int, String>{}).entries) {
      // Del puntaje que ya tiene se sacan marcas coherentes por criterio.
      final base = escala.numerica
          ? ((double.tryParse(valor) ?? 11) - 8) / 12
          : switch (valor) {
              'AD' => 1.0,
              'A' => .7,
              'B' => .4,
              _ => .1,
            };
      final m = c.enEquipo
          ? porValor.putIfAbsent(
              valor,
              () => _marcas(copia, base, niveles, azar),
            )
          : _marcas(copia, base, niveles, azar);
      await db.guardarMarcas(c.id, [est], m);
      final r = calcular(copia, m);
      if (r != null) {
        await db.ponerNota(c.id, est, valorEnEscala(copia, r, escala));
      }
    }
  }

  // Comentarios en las notas más bajas del examen.
  final eb = col('EB');
  if (eb != null) {
    final bajas = [
      for (final MapEntry(key: est, value: v)
          in (notas[eb.id] ?? const <int, String>{}).entries)
        if ((double.tryParse(v) ?? 20) < 11) est,
    ];
    for (final est in bajas.take(3)) {
      await db.guardarComentarioNota(eb.id, [
        est,
      ], 'Le costaron los problemas de aplicación. Rinde la recuperación.');
    }
    final altas = [
      for (final MapEntry(key: est, value: v)
          in (notas[eb.id] ?? const <int, String>{}).entries)
        if ((double.tryParse(v) ?? 0) >= 18) est,
    ];
    if (altas.isNotEmpty) {
      await db.guardarComentarioNota(eb.id, [
        altas.first,
      ], 'Excelente: resolvió todo con procedimiento completo.');
    }

    // Recuperación del examen para quienes desaprobaron (cuenta la más alta).
    if (bajas.isNotEmpty) {
      final rec = await db.crearColumna(
        RegistroColumnasCompanion.insert(
          cursoId: cursoId,
          periodo: periodo,
          orden: 0,
          codigo: 'EBR',
          tema: const Value('Recuperación del examen bimestral'),
          fecha: Value(eb.fecha),
          escala: Value(eb.escala),
        ),
      );
      await db.guardarConfigColumna(
        rec,
        ConfigColumna(
          recupera: eb.id,
          competencia: 'explica',
          bloqueada: cerrado,
        ),
      );
      for (final est in bajas) {
        await db.ponerNota(rec, est, '${11 + azar.nextInt(4)}');
      }
      // Queda justo a la derecha del examen.
      final orden = [
        for (final c in cols) ...[c.id, if (c.id == eb.id) rec],
      ];
      for (final (i, id) in orden.indexed) {
        await (db.update(db.registroColumnas)..where((c) => c.id.equals(id)))
            .write(RegistroColumnasCompanion(orden: Value(i + 1)));
      }
    }
  }

  // Promedio con pesos por tipo de evaluación, con un decimal y su letra,
  // fijo a la derecha. Los bimestres cerrados quedan con candado.
  final prom = col('Prom.');
  if (prom != null) {
    await db.guardarConfigColumna(
      prom.id,
      ConfigColumna(
        decimales: 1,
        mostrarLetra: true,
        bloqueada: cerrado,
        calculo: const Calculo(
          porGrupos: true,
          grupos: [
            GrupoPeso('Fichas', 'F', 30),
            GrupoPeso('Informes', 'T', 15),
            GrupoPeso('Prácticas', 'FB', 10),
            GrupoPeso('Exposiciones', 'EXP', 15),
            GrupoPeso('Examen', 'EB', 30),
          ],
          sinNota: SinNota.noCuenta,
        ),
      ),
    );
    await db.fijarColumna(prom, true);
  }

  // Nivel de logro de la competencia, calculado sin promediar letras.
  final nivel = await db.crearColumna(
    RegistroColumnasCompanion.insert(
      cursoId: cursoId,
      periodo: periodo,
      orden: 0,
      codigo: 'Niv.',
      tema: const Value('Nivel: Explica el mundo físico'),
      tipo: const Value('calculada'),
      escala: const Value('cneb'),
    ),
  );
  await db.guardarConfigColumna(
    nivel,
    ConfigColumna(
      competencia: 'explica',
      bloqueada: cerrado,
      calculo: const Calculo(
        tipo: TipoCalculo.nivel,
        seleccion: Seleccion.porCompetencia,
        filtro: 'explica',
        sinNota: SinNota.noCuenta,
      ),
    ),
  );
}

/// Marcas por criterio alrededor de [base] (0 = nivel más bajo, 1 = el más
/// alto), con algo de variación entre criterios.
Marcas _marcas(
  Instrumento ins,
  double base,
  int niveles,
  Random azar,
) => Marcas({
  for (final it in ins.items)
    it.id: ((base + (azar.nextDouble() - .5) * .35).clamp(0, 1) * (niveles - 1))
        .round(),
});
