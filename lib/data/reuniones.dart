import 'dart:convert';

import 'package:drift/drift.dart';

import 'database.dart';
import 'diario_db.dart';

/// Reuniones con la familia: primero se cita y, al reunirse, se llena el acta.
/// La reunión es una fila de Anecdotas (categoria = 'reunion'); lo que no
/// entra ahí va en el ajuste `reunion_datos_<id>`.

enum EstadoReunion { citada, hecha, noAsistio }

class DatosReunion {
  /// Las reuniones guardadas antes de tener citaciones ya se hicieron.
  final EstadoReunion estado;
  final String? hora; // HH:mm
  final String lugar;
  final String conversado;

  /// Evento de la agenda que avisa de la citación.
  final int? evento;
  const DatosReunion({
    this.estado = EstadoReunion.hecha,
    this.hora,
    this.lugar = '',
    this.conversado = '',
    this.evento,
  });

  /// Citada y la fecha ya pasó: falta contar qué pasó.
  bool faltaActa(String fecha, String hoy) =>
      estado == EstadoReunion.citada && fecha.compareTo(hoy) < 0;

  String aTexto() => jsonEncode({
    'e': estado.name,
    if (hora != null) 'h': hora,
    if (lugar.isNotEmpty) 'l': lugar,
    if (conversado.isNotEmpty) 'c': conversado,
    if (evento != null) 'ev': evento,
  });

  factory DatosReunion.deTexto(String? t) {
    try {
      final j = jsonDecode(t ?? '{}') as Map;
      return DatosReunion(
        estado: EstadoReunion.values.asNameMap()[j['e']] ?? EstadoReunion.hecha,
        hora: j['h'] as String?,
        lugar: j['l'] as String? ?? '',
        conversado: j['c'] as String? ?? '',
        evento: j['ev'] as int?,
      );
    } catch (_) {
      return const DatosReunion();
    }
  }
}

/// Motivos frecuentes para citar: (botón, texto de la citación).
const motivosCitacion = <(String, String)>[
  ('Notas', 'Conversar sobre su avance y cómo apoyarlo desde casa.'),
  ('Faltas', 'Conversar sobre sus inasistencias y tardanzas.'),
  ('Conducta', 'Conversar sobre su convivencia en el aula.'),
  ('Tareas', 'Conversar sobre las tareas y trabajos pendientes.'),
  ('Felicitar', 'Compartir sus logros y felicitar su esfuerzo.'),
];

/// Acuerdos frecuentes para el acta: (botón, línea que se agrega).
const acuerdosFrecuentes = <(String, String)>[
  (
    'Revisar cuaderno',
    'La familia revisará el cuaderno y las tareas cada noche.',
  ),
  ('Avisar faltas', 'La familia avisará el mismo día cuando falte.'),
  ('Trabajos pendientes', 'El estudiante entregará los trabajos pendientes.'),
  ('Normas del aula', 'El estudiante cumplirá las normas del aula.'),
  ('Informar avance', 'Desde el aula se informará el avance cada semana.'),
];

/// Con el motivo elegido: cambia la plantilla anterior, pero no borra lo que
/// escribió el docente.
String conMotivo(String actual, String motivo) {
  final t = actual.trim();
  if (t.isEmpty || motivosCitacion.any((m) => m.$2 == t)) return motivo;
  return t.contains(motivo) ? t : '$t\n$motivo';
}

/// Los acuerdos, uno por línea y sin la numeración escrita a mano.
List<String> lineasAcuerdos(String? t) => [
  for (final l in (t ?? '').split('\n'))
    if (l.replaceFirst(RegExp(r'^\s*(\d+[.)]|[-•])\s+'), '').trim() case final x
        when x.isNotEmpty)
      x,
];

extension ReunionesDb on KipuDb {
  static const _prefijo = 'reunion_datos_';

  Stream<Map<int, DatosReunion>> verDatosReuniones() =>
      (select(ajustes)..where((a) => a.clave.like('$_prefijo%'))).watch().map(
        (filas) => {
          for (final f in filas)
            ?int.tryParse(f.clave.substring(_prefijo.length)):
                DatosReunion.deTexto(f.valor),
        },
      );

  Future<DatosReunion> leerDatosReunion(int id) async =>
      DatosReunion.deTexto(await leerAjuste('$_prefijo$id'));

  /// Guarda la reunión y, si está citada, su evento en la agenda.
  /// [titulo] y [detalle] son del evento.
  Future<int> guardarReunion(
    AnecdotasCompanion a,
    DatosReunion d, {
    required String titulo,
    required int cursoId,
    String? detalle,
  }) => transaction(() async {
    final id = await guardarAnecdota(a);
    var evento = (await leerDatosReunion(id)).evento;
    if (d.estado == EstadoReunion.citada) {
      final e = EventosCompanion(
        fecha: a.fecha,
        hora: Value(d.hora),
        titulo: Value(titulo),
        tipo: const Value('reunion'),
        recordar: Value(d.hora == null ? 0 : 60),
        cursoId: Value(cursoId),
        detalle: Value(detalle),
      );
      // Si lo borró de la agenda, se vuelve a crear.
      final sigue =
          evento != null &&
          await (select(
                eventos,
              )..where((x) => x.id.equals(evento!))).getSingleOrNull() !=
              null;
      evento = await guardarEvento(sigue ? e.copyWith(id: Value(evento)) : e);
    }
    await guardarAjuste(
      '$_prefijo$id',
      DatosReunion(
        estado: d.estado,
        hora: d.hora,
        lugar: d.lugar,
        conversado: d.conversado,
        evento: evento,
      ).aTexto(),
    );
    return id;
  });

  /// Borra la reunión, sus datos y el aviso de la agenda.
  Future<void> borrarReunion(int id) => transaction(() async {
    final ev = (await leerDatosReunion(id)).evento;
    if (ev != null) await borrarEvento(ev);
    await borrarAnecdota(id);
    await (delete(ajustes)..where((a) => a.clave.equals('$_prefijo$id'))).go();
  });

  /// Curso y colegio, para la cabecera de la citación y del acta.
  Future<(Curso, Colegio)> cursoYColegio(int cursoId) async {
    final c = await (select(
      cursos,
    )..where((x) => x.id.equals(cursoId))).getSingle();
    final k = await (select(
      colegios,
    )..where((x) => x.id.equals(c.colegioId))).getSingle();
    return (c, k);
  }
}
