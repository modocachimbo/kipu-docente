import 'dart:convert';

import 'package:drift/drift.dart';

import 'calculo.dart';
import 'cneb.dart';
import 'columnas.dart';
import 'database.dart';
import 'instrumentos.dart';
import 'paises.dart';
import 'planificacion.dart' show capacidadesCneb;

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

  /// Área del CNEB de la que salen las competencias. Vacío: la del curso.
  final String area;

  /// Competencias agregadas a mano en cada periodo: {periodo: ids}. Las que ya
  /// tienen notas o niveles se ven solas.
  final Map<int, List<String>> abiertas;

  /// Si la tabla lleva la columna de conclusión descriptiva. La inserta el
  /// docente cuando la quiere; ocultarla no borra lo escrito.
  final bool conclusiones;

  const ModeloRegistro({
    this.cneb = false,
    this.escala = 'cneb',
    this.competencias = const [],
    this.area = '',
    this.abiertas = const {},
    this.conclusiones = false,
  });

  List<Competencia> get lista => [
    for (final c in competenciasCneb)
      if (competencias.contains(c.id)) c,
  ];

  /// Las del curso más todas las transversales, para que los códigos y los
  /// colores no cambien al activar una.
  List<Competencia> conTransversales(String nivel) => [
    for (final c in competenciasCneb)
      if (competencias.contains(c.id) ||
          (c.transversal && c.areas.containsKey(nivel)))
        c,
  ];

  ModeloRegistro copiar({
    bool? cneb,
    String? escala,
    List<String>? competencias,
    String? area,
    Map<int, List<String>>? abiertas,
    bool? conclusiones,
  }) => ModeloRegistro(
    cneb: cneb ?? this.cneb,
    escala: escala ?? this.escala,
    competencias: competencias ?? this.competencias,
    area: area ?? this.area,
    abiertas: abiertas ?? this.abiertas,
    conclusiones: conclusiones ?? this.conclusiones,
  );

  /// Agrega una competencia al registro de un periodo.
  ModeloRegistro abrir(int periodo, String id) => copiar(
    competencias: competencias.contains(id)
        ? competencias
        : [...competencias, id],
    abiertas: {
      ...abiertas,
      periodo: {...?abiertas[periodo], id}.toList(),
    },
  );

  /// La quita de ese periodo (si no tiene notas ni niveles deja de verse).
  ModeloRegistro cerrar(int periodo, String id) => copiar(
    abiertas: {
      ...abiertas,
      periodo: [
        for (final x in abiertas[periodo] ?? const <String>[])
          if (x != id) x,
      ],
    },
  );

  /// Las que se trabajan en un periodo: con notas, con niveles o agregadas.
  List<Competencia> visibles(
    int periodo,
    Map<String, List<RegistroColumna>> evidencias,
    PorCompetencia logros,
  ) => [
    for (final c in lista)
      if ((evidencias[c.id]?.isNotEmpty ?? false) ||
          (logros[c.id]?.isNotEmpty ?? false) ||
          (abiertas[periodo]?.contains(c.id) ?? false))
        c,
  ];

  String aTexto() => jsonEncode({
    'modelo': cneb ? 'cneb' : 'libre',
    'escala': escala,
    'competencias': competencias,
    if (area.isNotEmpty) 'area': area,
    if (conclusiones) 'conclusiones': true,
    if (abiertas.isNotEmpty)
      'abiertas': {for (final e in abiertas.entries) '${e.key}': e.value},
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
        area: j['area'] as String? ?? '',
        conclusiones: j['conclusiones'] == true,
        abiertas: {
          for (final e in ((j['abiertas'] as Map?) ?? const {}).entries)
            ?int.tryParse('${e.key}'): [for (final c in e.value as List) '$c'],
        },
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

/// Las competencias que le tocan al curso por su área. Vacío si el área del
/// curso no es del CNEB (el docente escoge una). Las transversales no van:
/// se activan si las evalúa.
List<String> competenciasDelCurso(Curso c) {
  final area = [
    for (final x in competenciasCneb)
      if (!x.transversal && c.area != null && x.areas[c.nivel] == c.area) x.id,
  ];
  return area;
}

/// Competencias transversales del nivel.
List<Competencia> transversales(String nivel) => [
  for (final x in competenciasCneb)
    if (x.transversal && x.areas.containsKey(nivel)) x,
];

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
  // En la pantalla van por capacidad; aquí importa cuál es más reciente.
  evidencias = [...evidencias]
    ..sort((a, b) => a.columna.orden.compareTo(b.columna.orden));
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
  // Dentro de cada competencia, por capacidad.
  for (final MapEntry(key: comp, value: cols) in r.entries) {
    r[comp] = [for (final (_, l) in porCapacidad(comp, cols, configs)) ...l];
  }
  return (evidencias: r, otras: otras);
}

/// Columnas de una competencia agrupadas por capacidad, en el orden del
/// currículo; luego las que escribió el docente y al final ('') las que evalúan
/// varias a la vez.
List<(String, List<RegistroColumna>)> porCapacidad(
  String comp,
  List<RegistroColumna> columnas,
  Map<int, ConfigColumna> configs,
) {
  final caps = capacidadesCneb[comp] ?? const <String>[];
  String de(RegistroColumna c) => configs[c.id]?.capacidad ?? '';

  return [
    for (final cap in {
      ...caps,
      for (final c in columnas)
        if (de(c).isNotEmpty) de(c),
      '',
    })
      if (columnas.where((c) => de(c) == cap).toList() case final l
          when l.isNotEmpty)
        (cap, l),
  ];
}

/// Posición del nivel en la escala: 0 es el más alto; -1 si no tiene.
int indiceNivel(String? v, Escala e) {
  if (v == null) return -1;
  if (!e.numerica) return e.valores.indexWhere((x) => x.codigo == v);
  final n = double.tryParse(v.replaceAll(',', '.'));
  if (n == null) return -1;
  return e.valores.indexWhere((x) => x.desde != null && n >= x.desde!);
}

/// Cuántos estudiantes hay en cada nivel de la escala.
List<int> contarNiveles(Iterable<String?> valores, Escala e) {
  final r = List.filled(e.valores.length, 0);
  for (final v in valores) {
    final i = indiceNivel(v, e);
    if (i >= 0) r[i]++;
  }
  return r;
}

/// Ciclo de la EBR según el nivel y el grado ('' si no se reconoce).
String cicloEbr(Curso c) {
  final n = int.tryParse(RegExp(r'\d+').firstMatch(c.grado)?.group(0) ?? '');
  if (n == null) return '';
  return switch (c.nivel) {
    'Inicial' => n < 3 ? 'I' : 'II',
    'Primaria' => n <= 2 ? 'III' : (n <= 4 ? 'IV' : 'V'),
    'Secundaria' => n <= 2 ? 'VI' : 'VII',
    _ => '',
  };
}

/// Datos del colegio que van en el encabezado del registro.
class DatosOficiales {
  final String dre;
  final String ugel;
  final String codigo;
  const DatosOficiales({this.dre = '', this.ugel = '', this.codigo = ''});

  factory DatosOficiales.deTexto(String? v) {
    if (v == null || v.isEmpty) return const DatosOficiales();
    try {
      final j = jsonDecode(v) as Map<String, dynamic>;
      return DatosOficiales(
        dre: j['dre'] as String? ?? '',
        ugel: j['ugel'] as String? ?? '',
        codigo: j['codigo'] as String? ?? '',
      );
    } catch (_) {
      return const DatosOficiales();
    }
  }

  String aTexto() => jsonEncode({'dre': dre, 'ugel': ugel, 'codigo': codigo});

  /// «DRE Lima Provincias · UGEL 09 · Código modular 0123456».
  String get linea => [
    if (dre.isNotEmpty) _con('DRE', dre),
    if (ugel.isNotEmpty) _con('UGEL', ugel),
    if (codigo.isNotEmpty) 'Código modular $codigo',
  ].join(' · ');

  static String _con(String sigla, String v) =>
      v.toUpperCase().startsWith(sigla) ? v : '$sigla $v';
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

  Future<DatosOficiales> leerOficiales(int colegioId) async =>
      DatosOficiales.deTexto(await leerAjuste('oficial_colegio_$colegioId'));

  Future<void> guardarOficiales(int colegioId, DatosOficiales d) =>
      guardarAjuste('oficial_colegio_$colegioId', d.aTexto());

  /// Niveles de logro de todo el año: {periodo: {competencia: ...}}.
  Stream<Map<int, PorCompetencia>> verLogrosAnio(int cursoId) =>
      (select(notas).join([
        innerJoin(estudiantes, estudiantes.id.equalsExp(notas.estudianteId)),
      ])..where(estudiantes.cursoId.equals(cursoId))).watch().map((filas) {
        final r = <int, PorCompetencia>{};
        for (final f in filas) {
          final n = f.readTable(notas);
          ((r[n.periodo] ??= {})[n.competencia] ??= {})[n.estudianteId] =
              n.nota;
        }
        return r;
      });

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
  ) =>
      guardarConclusiones(cursoId, periodo, competencia, {estudianteId: texto});

  /// Varias a la vez: {estudianteId: texto}. Un texto vacío la quita.
  Future<void> guardarConclusiones(
    int cursoId,
    int periodo,
    String competencia,
    Map<int, String> textos,
  ) => transaction(() async {
    final m = _mapa(await leerAjuste(_claveConclusiones(cursoId)));
    for (final MapEntry(key: id, value: texto) in textos.entries) {
      final k = '$periodo|$competencia|$id';
      if (texto.trim().isEmpty) {
        m.remove(k);
      } else {
        m[k] = texto.trim();
      }
    }
    await guardarAjuste(_claveConclusiones(cursoId), jsonEncode(m));
  });
}
