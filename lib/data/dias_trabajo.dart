import 'dart:convert';

import 'package:drift/drift.dart';

import 'academico.dart';
import 'database.dart';
import 'paises.dart';

/// Días trabajados del docente en cada colegio. Salen solos de la asistencia
/// y del diario de clases; lo puesto a mano manda y va en el ajuste
/// `dias_trabajo_<colegioId>`: {fecha: marca}.

/// Por qué no trabajó un día.
const motivosTrabajo = {
  'feriado': 'Feriado',
  'descanso': 'Descanso',
  'vacaciones': 'Vacaciones',
  'permiso': 'Permiso',
  'medico': 'Descanso médico',
  'suspension': 'Clases suspendidas',
  'otro': 'Otro',
};

/// Lo que el docente puso a mano en un día.
class MarcaDia {
  /// true = trabajó, false = no trabajó, null = según la asistencia.
  final bool? trabajo;

  /// Minutos de clase; null = los de su horario.
  final int? minutos;
  final String nota;

  /// Clave de [motivosTrabajo] si no trabajó; null = sin motivo.
  final String? motivo;
  const MarcaDia({this.trabajo, this.minutos, this.nota = '', this.motivo});

  bool get vacia =>
      trabajo == null && minutos == null && nota.isEmpty && motivo == null;

  Map<String, Object?> aJson() => {
    if (trabajo != null) 't': trabajo,
    if (minutos != null) 'm': minutos,
    if (nota.isNotEmpty) 'n': nota,
    if (motivo != null) 'p': motivo,
  };

  factory MarcaDia.deJson(Map j) => MarcaDia(
    trabajo: j['t'] as bool?,
    minutos: (j['m'] as num?)?.toInt(),
    nota: j['n'] as String? ?? '',
    motivo: motivosTrabajo.containsKey(j['p']) ? j['p'] as String : null,
  );
}

class DiaTrabajo {
  final String fecha; // yyyy-MM-dd
  /// Ese día tomó asistencia o anotó una clase.
  final bool registrado;
  final int minutosHorario;
  final MarcaDia marca;

  /// Nombre del feriado (nacional o puesto en la Agenda), si lo es.
  final String? feriado;

  /// Tenía clases en su horario, ya pasó y no hay nada registrado.
  final bool porConfirmar;
  const DiaTrabajo(
    this.fecha, {
    this.registrado = false,
    this.minutosHorario = 0,
    this.marca = const MarcaDia(),
    this.feriado,
    this.porConfirmar = false,
  });

  bool get trabajado => marca.trabajo ?? registrado;

  /// Clave del motivo por el que no trabajó. Un feriado lo trae solo.
  String? get motivo =>
      trabajado ? null : marca.motivo ?? (feriado == null ? null : 'feriado');

  /// «Feriado: Navidad», «Permiso: trámite».
  String get textoMotivo {
    final detalle = marca.nota.isNotEmpty
        ? marca.nota
        : motivo == 'feriado'
        ? feriado ?? ''
        : '';
    return [
      if (motivo != null) motivosTrabajo[motivo]!,
      if (detalle.isNotEmpty) detalle,
    ].join(': ');
  }

  /// Va en la lista de días no trabajados: le tocaba clase o lo puso a mano.
  bool get ausencia =>
      motivo != null && (minutosHorario > 0 || marca.motivo != null);
  int get minutos => trabajado ? marca.minutos ?? minutosHorario : 0;
}

/// «4 h 30 min».
String textoMinutos(int m) {
  final h = m ~/ 60, r = m % 60;
  return [if (h > 0 || r == 0) '$h h', if (r > 0) '$r min'].join(' ');
}

/// Lee «4», «4.5», «4,5» o «4:30» como horas. null si no se entiende.
int? leerHoras(String s) {
  final t = s.trim().replaceAll(',', '.');
  final reloj = RegExp(r'^(\d{1,2}):([0-5]\d)$').firstMatch(t);
  final m = reloj != null
      ? int.parse(reloj[1]!) * 60 + int.parse(reloj[2]!)
      : switch (double.tryParse(t)) {
          final h? when h.isFinite => (h * 60).round(),
          _ => null,
        };
  return m == null || m < 0 || m > 24 * 60 ? null : m;
}

int _min(String hhmm) =>
    int.parse(hhmm.substring(0, 2)) * 60 + int.parse(hhmm.substring(3, 5));

extension DiasTrabajoDb on KipuDb {
  String _clave(int colegio) => 'dias_trabajo_$colegio';

  Future<Map<String, MarcaDia>> leerMarcasTrabajo(int colegio) async {
    try {
      final j = jsonDecode(await leerAjuste(_clave(colegio)) ?? '{}') as Map;
      return {
        for (final MapEntry(key: f, value: m) in j.entries)
          f as String: MarcaDia.deJson(m as Map),
      };
    } catch (_) {
      return {};
    }
  }

  Future<void> marcarTrabajo(int colegio, String fecha, MarcaDia m) =>
      transaction(() async {
        final todas = await leerMarcasTrabajo(colegio);
        m.vacia ? todas.remove(fecha) : todas[fecha] = m;
        await guardarAjuste(
          _clave(colegio),
          jsonEncode({for (final e in todas.entries) e.key: e.value.aJson()}),
        );
      });

  /// Cada día del rango por colegio: {colegioId: [días]}, en orden. Hasta
  /// [hoy] se marcan los que faltan confirmar.
  Stream<Map<int, List<DiaTrabajo>>> verDiasTrabajo(
    DateTime desde,
    DateTime hasta, {
    DateTime? hoy,
  }) =>
      alCambiar({
        asistencias,
        estudiantes,
        cursos,
        clasesDiario,
        horarios,
        eventos,
        ajustes,
        colegios,
      }).asyncMap(
        (_) => _diasTrabajo(desde, hasta, claveFecha(hoy ?? DateTime.now())),
      );

  Future<Map<int, List<DiaTrabajo>>> _diasTrabajo(
    DateTime desde,
    DateTime hasta,
    String hoy,
  ) async {
    final d1 = claveFecha(desde), d2 = claveFecha(hasta);
    final registrados = {
      for (final f in await customSelect(
        'SELECT DISTINCT c.colegio_id AS col, a.fecha AS f FROM asistencias a '
        'JOIN estudiantes e ON e.id = a.estudiante_id '
        'JOIN cursos c ON c.id = e.curso_id WHERE a.fecha BETWEEN ?1 AND ?2 '
        'UNION SELECT c.colegio_id, d.fecha FROM clases_diario d '
        'JOIN cursos c ON c.id = d.curso_id WHERE d.fecha BETWEEN ?1 AND ?2',
        variables: [Variable(d1), Variable(d2)],
      ).get())
        (f.read<int>('col'), f.read<String>('f')),
    };
    final deCurso = {for (final c in await select(cursos).get()) c.id: c};
    final clases = await select(horarios).get();
    final feriados = [
      for (final e in await select(eventos).get())
        if (e.tipo == 'feriado') e,
    ];
    final configs = {
      for (var a = desde.year; a <= hasta.year; a++)
        a: await verConfigAcademica(a).first,
    };
    final nacionales = {
      for (final c in configs.values)
        ...paisPorCodigo(c.pais).feriadosDe(c.anio),
    };
    final r = <int, List<DiaTrabajo>>{};
    for (final col in await select(colegios).get()) {
      final marcas = await leerMarcasTrabajo(col.id);
      final l = r[col.id] = [];
      for (
        var d = DateTime(desde.year, desde.month, desde.day);
        !d.isAfter(hasta);
        d = DateTime(d.year, d.month, d.day + 1)
      ) {
        final f = claveFecha(d);
        var minutos = 0;
        for (final h in clases) {
          final c = deCurso[h.cursoId];
          if (h.dia == d.weekday &&
              c?.colegioId == col.id &&
              (c?.anio == null || c!.anio == d.year)) {
            minutos += _min(h.fin) - _min(h.inicio);
          }
        }
        final registrado = registrados.contains((col.id, f));
        final marca = marcas[f] ?? const MarcaDia();
        final feriado =
            nacionales[f] ??
            feriados
                .where(
                  (e) =>
                      (e.colegioId == null || e.colegioId == col.id) &&
                      ocurreEl(e.fecha, e.repetir, f),
                )
                .firstOrNull
                ?.titulo;
        // Solo dentro de un periodo con fechas: en vacaciones no se pregunta.
        final enClases = configs[d.year]!.periodos.any(
          (p) =>
              p.inicio != null &&
              p.fin != null &&
              f.compareTo(p.inicio!) >= 0 &&
              f.compareTo(p.fin!) <= 0,
        );
        l.add(
          DiaTrabajo(
            f,
            registrado: registrado,
            minutosHorario: minutos,
            marca: marca,
            feriado: feriado,
            porConfirmar:
                minutos > 0 &&
                !registrado &&
                marca.trabajo == null &&
                marca.motivo == null &&
                f.compareTo(hoy) < 0 &&
                enClases &&
                feriado == null,
          ),
        );
      }
    }
    return r;
  }
}
