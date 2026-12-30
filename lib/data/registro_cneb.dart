import 'dart:convert';

import 'package:drift/drift.dart';

import 'calculo.dart';
import 'cneb.dart';
import 'columnas.dart';
import 'database.dart';
import 'instrumentos.dart';
import 'paises.dart';

/// Registro por competencias (CNEB), el que piden los colegios estatales.
///
/// Usa las mismas columnas y notas que el registro libre: cada columna es una
/// evidencia de una competencia (`ConfigColumna.competencia`). Al final del
/// periodo el docente pone un nivel de logro por competencia (tabla Notas) y,
/// si hace falta, una conclusión descriptiva. Cambiar de modelo no borra nada.

/// Largo de la conclusión descriptiva que acepta el SIAGIE.
const maxConclusion = 350;

/// Qué modelo de registro usa un curso. Se guarda en
/// `registro_modelo_<cursoId>`.
class ModeloRegistro {
  final bool cneb;

  /// Escala del nivel de logro: 'cneb' (AD, A, B, C) o 'vigesimal' (0 a 20).
  final String escala;

  /// Ids de las competencias que se evalúan en el curso.
  final List<String> competencias;

  const ModeloRegistro({
    this.cneb = false,
    this.escala = 'cneb',
    this.competencias = const [],
  });

  List<Competencia> get lista => [
    for (final c in competenciasCneb)
      if (competencias.contains(c.id)) c,
  ];

  ModeloRegistro copiar({
    bool? cneb,
    String? escala,
    List<String>? competencias,
  }) => ModeloRegistro(
    cneb: cneb ?? this.cneb,
    escala: escala ?? this.escala,
    competencias: competencias ?? this.competencias,
  );

  String aTexto() => jsonEncode({
    'modelo': cneb ? 'cneb' : 'libre',
    'escala': escala,
    'competencias': competencias,
  });

  static ModeloRegistro deTexto(String? v) {
    if (v == null || v.isEmpty) return const ModeloRegistro();
    try {
      final j = jsonDecode(v) as Map<String, dynamic>;
      return ModeloRegistro(
        cneb: j['modelo'] == 'cneb',
        escala: j['escala'] as String? ?? 'cneb',
        competencias: [
          for (final c in (j['competencias'] as List?) ?? const []) '$c',
        ],
      );
    } catch (_) {
      return const ModeloRegistro();
    }
  }
}

/// Desde 2027 vuelve la nota de 0 a 20 a partir de 2.° de primaria
/// (RM 751-2026-MINEDU). Inicial y 1.° de primaria siguen con letras.
String escalaCnebSugerida(Curso c, int anio) {
  if (anio < 2027 || c.nivel == 'Inicial') return 'cneb';
  if (c.nivel == 'Primaria' && c.grado.trim().startsWith('1')) return 'cneb';
  return 'vigesimal';
}

/// Competencias del nivel del curso, agrupadas por área.
Map<String, List<Competencia>> competenciasPorArea(String nivel) {
  final r = <String, List<Competencia>>{};
  for (final a in ordenAreas) {
    final l = [
      for (final c in competenciasCneb)
        if (c.areas[nivel] == a) c,
    ];
    if (l.isNotEmpty) r[a] = l;
  }
  return r;
}

/// Las competencias que le tocan al curso por su área, más las transversales.
/// Vacío si el área del curso no es del CNEB (el docente las elige).
List<String> competenciasDelCurso(Curso c) {
  final area = [
    for (final x in competenciasCneb)
      if (!x.transversal && c.area != null && x.areas[c.nivel] == c.area) x.id,
  ];
  if (area.isEmpty) return const [];
  return [
    ...area,
    for (final x in competenciasCneb)
      if (x.transversal && x.areas.containsKey(c.nivel)) x.id,
  ];
}

/// Código corto de cada competencia: C1, C2… y T1, T2 las transversales.
Map<String, String> codigosCompetencias(List<Competencia> l) {
  var c = 0, t = 0;
  return {for (final x in l) x.id: x.transversal ? 'T${++t}' : 'C${++c}'};
}

/// En inicio: C en letras o desaprobado en números. Pide conclusión.
bool enInicio(String? v, Escala e) {
  if (v == null || v.isEmpty) return false;
  if (e.numerica) {
    final n = double.tryParse(v.replaceAll(',', '.'));
    return n != null && e.aprueba != null && n < e.aprueba!;
  }
  return e.valores.isNotEmpty && v == e.valores.last.codigo;
}

/// Una evidencia del estudiante: la columna, su escala y la nota.
typedef Evidencia = ({RegistroColumna columna, Escala escala, String? valor});

/// Nivel que Kipu propone a partir de las evidencias. En letras es el más
/// frecuente (las letras no se promedian); en números, el promedio. El
/// docente decide.
Desglose sugerirLogro(
  List<Evidencia> evidencias,
  Escala salida, {
  Map<String, List<double>> equivalencias = const {},
  List<double>? tramos,
}) {
  final valores = {for (final e in evidencias) e.columna.id: e.valor};
  Desglose calcular(List<Evidencia> evidencias, ModoNivel modo) =>
      calcularCelda(
        c: Calculo(
          tipo: TipoCalculo.nivel,
          nivel: modo,
          sinNota: SinNota.noCuenta,
        ),
        salida: salida,
        cfg: const ConfigColumna(),
        cols: [
          for (final e in evidencias)
            ColumnaDato(
              id: e.columna.id,
              codigo: e.columna.codigo,
              tema: e.columna.tema ?? '',
              periodo: e.columna.periodo,
              orden: e.columna.orden,
              tipo: e.columna.tipo,
              escala: e.escala,
            ),
        ],
        valor: (c) => valores[c.id],
        equivalencias: equivalencias,
        tramos: tramos,
      );
  final r = calcular(evidencias, ModoNivel.frecuente);
  if (salida.numerica || r.valor == null) return r;
  // Si dos niveles empatan, vale el de la evidencia más reciente.
  final niveles = [
    for (final e in evidencias) ?calcular([e], ModoNivel.ultima).valor,
  ];
  int veces(String v) => niveles.where((x) => x == v).length;
  final maximo = veces(r.valor!);
  final reciente = niveles.lastWhere((v) => veces(v) == maximo);
  return reciente == r.valor
      ? r
      : Desglose(
          reciente,
          r.lineas,
          '${r.resumen}. Empate: vale la más reciente',
        );
}

/// Separa las columnas de notas por competencia. Lo que no es evidencia de
/// ninguna (promedios, asistencia, columnas sin competencia) va en `otras`.
({Map<String, List<RegistroColumna>> evidencias, List<RegistroColumna> otras})
repartirPorCompetencia(
  List<Competencia> comps,
  List<RegistroColumna> columnas,
  Map<int, ConfigColumna> configs,
  Map<int, Instrumento> instrumentos,
) {
  final ids = {for (final c in comps) c.id};
  final r = <String, List<RegistroColumna>>{};
  final otras = <RegistroColumna>[];
  for (final c in columnas) {
    var comp = configs[c.id]?.competencia ?? '';
    // Sin competencia elegida, vale la del instrumento con que se evalúa.
    if (comp.isEmpty) {
      comp =
          instrumentos[c.id]?.competencias.where(ids.contains).firstOrNull ??
          '';
    }
    if (ids.contains(comp) && c.tipo != 'calculada') {
      (r[comp] ??= []).add(c);
    } else {
      otras.add(c);
    }
  }
  return (evidencias: r, otras: otras);
}

/// {competencia: {estudianteId: texto}}
typedef PorCompetencia = Map<String, Map<int, String>>;

extension RegistroCnebDb on KipuDb {
  static String _claveModelo(int curso) => 'registro_modelo_$curso';
  static String _claveConclusiones(int curso) => 'conclusiones_cneb_$curso';

  Stream<ModeloRegistro> verModeloRegistro(int cursoId) =>
      verAjuste(_claveModelo(cursoId)).map(ModeloRegistro.deTexto);

  Future<ModeloRegistro> leerModeloRegistro(int cursoId) async =>
      ModeloRegistro.deTexto(await leerAjuste(_claveModelo(cursoId)));

  Future<void> guardarModeloRegistro(int cursoId, ModeloRegistro m) =>
      guardarAjuste(_claveModelo(cursoId), m.aTexto());

  /// Niveles de logro del curso en un periodo.
  Stream<PorCompetencia> verLogros(int cursoId, int periodo) {
    final q =
        select(notas).join([
          innerJoin(estudiantes, estudiantes.id.equalsExp(notas.estudianteId)),
        ])..where(
          estudiantes.cursoId.equals(cursoId) & notas.periodo.equals(periodo),
        );
    return q.watch().map((filas) {
      final r = <String, Map<int, String>>{};
      for (final f in filas) {
        final n = f.readTable(notas);
        (r[n.competencia] ??= {})[n.estudianteId] = n.nota;
      }
      return r;
    });
  }

  /// Pone (o quita, con null) el nivel de logro de varios estudiantes.
  Future<void> ponerLogros(
    int periodo,
    String competencia,
    Map<int, String?> valores,
  ) => transaction(() async {
    await (delete(notas)..where(
          (n) =>
              n.periodo.equals(periodo) &
              n.competencia.equals(competencia) &
              n.estudianteId.isIn(valores.keys),
        ))
        .go();
    for (final MapEntry(key: e, value: v) in valores.entries) {
      if (v == null || v.isEmpty) continue;
      await into(notas).insert(
        NotasCompanion.insert(
          estudianteId: e,
          periodo: periodo,
          competencia: competencia,
          nota: v,
        ),
      );
    }
  });

  // Conclusiones descriptivas: un JSON por curso, {"periodo|comp|est": texto}.

  Map<String, String> _mapa(String? v) {
    if (v == null || v.isEmpty) return {};
    try {
      return {
        for (final e in (jsonDecode(v) as Map<String, dynamic>).entries)
          e.key: '${e.value}',
      };
    } catch (_) {
      return {};
    }
  }

  Stream<PorCompetencia> verConclusiones(int cursoId, int periodo) =>
      verAjuste(_claveConclusiones(cursoId)).map((v) {
        final r = <String, Map<int, String>>{};
        for (final e in _mapa(v).entries) {
          final p = e.key.split('|');
          if (p.length != 3 || p[0] != '$periodo') continue;
          final est = int.tryParse(p[2]);
          if (est != null) (r[p[1]] ??= {})[est] = e.value;
        }
        return r;
      });

  Future<void> guardarConclusion(
    int cursoId,
    int periodo,
    String competencia,
    int estudianteId,
    String texto,
  ) => transaction(() async {
    final m = _mapa(await leerAjuste(_claveConclusiones(cursoId)));
    final k = '$periodo|$competencia|$estudianteId';
    if (texto.trim().isEmpty) {
      m.remove(k);
    } else {
      m[k] = texto.trim();
    }
    await guardarAjuste(_claveConclusiones(cursoId), jsonEncode(m));
  });
}
