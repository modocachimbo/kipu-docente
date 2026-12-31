import 'package:drift/drift.dart';

import 'academico.dart';
import 'database.dart';
import 'paises.dart';
import 'registro_cneb.dart';

/// Pasar los cursos y estudiantes de un año escolar al siguiente. Se crean
/// cursos nuevos: los del año anterior quedan intactos con sus notas.

/// Qué pasa con una sección en el año nuevo.
enum Paso {
  /// El mismo salón, un grado más arriba y con sus estudiantes.
  suben,

  /// El docente repite el grado: curso igual y lista vacía.
  listaNueva,

  /// Ya no enseña ahí.
  no,
}

/// Un salón (colegio, nivel, grado y sección) con todos sus cursos.
class SeccionAnio {
  final Colegio colegio;
  final String nivel;
  final String grado;
  final String seccion;
  final List<Curso> cursos;

  /// Los que terminaron el año, sin repetir aunque lleven varios cursos.
  final List<Estudiante> estudiantes;
  const SeccionAnio({
    required this.colegio,
    required this.nivel,
    required this.grado,
    required this.seccion,
    required this.cursos,
    required this.estudiantes,
  });

  /// El grado que sigue, o null si es el último del nivel.
  String? get gradoSiguiente {
    final l = paisPorCodigo(colegio.pais).grados[nivel] ?? const <String>[];
    final i = l.indexOf(grado);
    return i < 0 || i + 1 >= l.length ? null : l[i + 1];
  }

  Paso get sugerido => gradoSiguiente == null ? Paso.no : Paso.suben;
}

/// Lo que eligió el docente para una sección.
class PlanSeccion {
  final Paso paso;
  final String seccion;

  /// Estudiantes que no pasan (repiten o se cambian de colegio).
  final Set<String> sinPasar;
  const PlanSeccion(this.paso, this.seccion, [this.sinPasar = const {}]);

  PlanSeccion copiar({Paso? paso, String? seccion, Set<String>? sinPasar}) =>
      PlanSeccion(
        paso ?? this.paso,
        seccion ?? this.seccion,
        sinPasar ?? this.sinPasar,
      );
}

/// Un estudiante está una vez por curso: se reconoce por su nombre.
String claveEstudiante(Estudiante e) =>
    '${e.apellidos}|${e.nombres}'.toLowerCase().replaceAll(RegExp(r'\s+'), ' ');

String _gradoNuevo(SeccionAnio s, PlanSeccion p) =>
    p.paso == Paso.suben ? s.gradoSiguiente ?? s.grado : s.grado;

/// Identifica un curso dentro de un año.
String _destino(int colegio, String nivel, String grado, String sec, Curso c) =>
    [colegio, nivel, grado, sec, c.nombre].join('|').toLowerCase();

/// Cursos que quedarían dos veces en el año nuevo («4.° año B · Química»).
List<String> cursosRepetidos(List<(SeccionAnio, PlanSeccion)> planes) {
  final vistos = <String>{}, r = <String>{};
  for (final (s, p) in planes) {
    if (p.paso == Paso.no) continue;
    final g = _gradoNuevo(s, p);
    for (final c in s.cursos) {
      if (!vistos.add(_destino(s.colegio.id, s.nivel, g, p.seccion, c))) {
        r.add('$g ${p.seccion} · ${c.nombre}');
      }
    }
  }
  return r.toList();
}

/// Lo que se creó, para avisar y poder deshacerlo.
class ResultadoAnio {
  final List<int> cursos;
  final int estudiantes;

  /// Cursos que ya estaban en el año nuevo y no se tocaron.
  final int yaEstaban;
  final String? _anioAntes;
  final String? _configCreada;
  const ResultadoAnio(
    this.cursos,
    this.estudiantes,
    this.yaEstaban,
    this._anioAntes,
    this._configCreada,
  );
}

extension PasarAnioDb on KipuDb {
  /// Las secciones de un año, ordenadas por colegio y grado.
  Future<List<SeccionAnio>> seccionesDe(int anio) async {
    final filas =
        await (select(cursos).join([
                innerJoin(colegios, colegios.id.equalsExp(cursos.colegioId)),
              ])
              ..where(cursos.anio.equals(anio))
              ..orderBy([
                OrderingTerm.asc(colegios.nombre),
                OrderingTerm.asc(cursos.nivel),
                OrderingTerm.asc(cursos.grado),
                OrderingTerm.asc(cursos.seccion),
                OrderingTerm.asc(cursos.nombre),
              ]))
            .get();
    final grupos = <String, (Colegio, List<Curso>)>{};
    for (final f in filas) {
      final c = f.readTable(cursos);
      final k = [c.colegioId, c.nivel, c.grado, c.seccion].join('|');
      (grupos[k] ??= (f.readTable(colegios), [])).$2.add(c);
    }
    return [
      for (final (col, lista) in grupos.values)
        SeccionAnio(
          colegio: col,
          nivel: lista.first.nivel,
          grado: lista.first.grado,
          seccion: lista.first.seccion,
          cursos: lista,
          estudiantes: {
            for (final c in lista)
              for (final e in await verEstudiantes(c.id).first)
                if (e.hasta == null) claveEstudiante(e): e,
          }.values.toList()..sort((a, b) => a.apellidos.compareTo(b.apellidos)),
        ),
    ];
  }

  Future<ResultadoAnio> pasarDeAnio({
    required int desde,
    required int hacia,
    required List<(SeccionAnio, PlanSeccion)> planes,
  }) => transaction(() async {
    final antes = await leerAjuste('anio_activo');
    // Las mismas escalas y periodos; las fechas son de cada año.
    final claveConfig = 'academico_$hacia';
    String? configCreada;
    if (await leerAjuste(claveConfig) == null) {
      final c = await verConfigAcademica(desde).first;
      await guardarConfigAcademica(
        ConfigAcademica(
          anio: hacia,
          pais: c.pais,
          tipoPeriodo: c.tipoPeriodo,
          periodos: [for (final p in c.periodos) Periodo(p.nombre)],
          escalas: c.escalas,
          escalaPorDefecto: c.escalaPorDefecto,
        ),
      );
      configCreada = claveConfig;
    }
    final hay = {
      for (final c in await (select(
        cursos,
      )..where((c) => c.anio.equals(hacia))).get())
        _destino(c.colegioId, c.nivel, c.grado, c.seccion, c),
    };
    final creados = <int>[];
    final nombres = <String>{};
    var yaEstaban = 0;
    for (final (s, p) in planes) {
      if (p.paso == Paso.no) continue;
      final grado = _gradoNuevo(s, p);
      for (final c in s.cursos) {
        if (!hay.add(_destino(s.colegio.id, s.nivel, grado, p.seccion, c))) {
          yaEstaban++;
          continue;
        }
        final id = await crearCurso(
          CursosCompanion.insert(
            colegioId: c.colegioId,
            nivel: c.nivel,
            grado: grado,
            seccion: p.seccion,
            nombre: c.nombre,
            area: Value(c.area),
            anio: Value(hacia),
          ),
        );
        creados.add(id);
        await _copiarModelo(c, id, desde, hacia);
        if (p.paso != Paso.suben) continue;
        for (final e in await verEstudiantes(c.id).first) {
          final k = claveEstudiante(e);
          if (e.hasta != null || p.sinPasar.contains(k)) continue;
          nombres.add('${s.colegio.id}|${s.nivel}|${s.grado}|${s.seccion}|$k');
          // Todo lo personal pasa; las observaciones son del año anterior.
          await into(estudiantes).insert(
            e
                .toCompanion(false)
                .copyWith(
                  id: const Value.absent(),
                  cursoId: Value(id),
                  desde: const Value(1),
                  observaciones: const Value(null),
                  creado: Value(DateTime.now()),
                ),
          );
        }
      }
    }
    await guardarAjuste('anio_activo', '$hacia');
    return ResultadoAnio(
      creados,
      nombres.length,
      yaEstaban,
      antes,
      configCreada,
    );
  });

  /// El curso nuevo usa el mismo modelo de registro (libre o CNEB).
  Future<void> _copiarModelo(Curso viejo, int id, int desde, int hacia) async {
    final m = await leerModeloRegistro(viejo.id);
    if (!m.cneb && m.competencias.isEmpty) return;
    final nuevo = await verCurso(id).first;
    await guardarModeloRegistro(
      id,
      m.copiar(
        abiertas: const {},
        // Si usaba la escala de ese año, toma la del nuevo.
        escala: m.escala == escalaCnebSugerida(viejo, desde)
            ? escalaCnebSugerida(nuevo, hacia)
            : m.escala,
      ),
    );
  }

  /// Quita lo que creó [pasarDeAnio] y vuelve al año de antes.
  Future<void> deshacerAnio(ResultadoAnio r) => transaction(() async {
    await (delete(cursos)..where((c) => c.id.isIn(r.cursos))).go();
    final config = r._configCreada;
    await (delete(ajustes)..where(
          (a) =>
              a.clave.isIn([?config, if (r._anioAntes == null) 'anio_activo']),
        ))
        .go();
    if (r._anioAntes case final a?) await guardarAjuste('anio_activo', a);
    await limpiarAjustesHuerfanos();
  });
}
