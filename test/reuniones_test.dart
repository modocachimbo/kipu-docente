import 'package:drift/drift.dart' show Value, driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:kipu/data/database.dart';
import 'package:kipu/data/diario_db.dart';
import 'package:kipu/data/reuniones.dart';
import 'package:kipu/screens/reunion_exportar.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  Future<(KipuDb, int, int)> base() async {
    final db = KipuDb(NativeDatabase.memory());
    addTearDown(db.close);
    final col = await db
        .into(db.colegios)
        .insert(ColegiosCompanion.insert(nombre: 'I.E. Prueba'));
    final cur = await db
        .into(db.cursos)
        .insert(
          CursosCompanion.insert(
            colegioId: col,
            nivel: 'Secundaria',
            grado: '3.°',
            seccion: 'A',
            nombre: 'Química',
          ),
        );
    final est = await db
        .into(db.estudiantes)
        .insert(
          EstudiantesCompanion.insert(
            cursoId: cur,
            apellidos: 'Quispe',
            nombres: 'Ana',
          ),
        );
    return (db, cur, est);
  }

  AnecdotasCompanion fila(int est, String fecha, {int? id}) =>
      AnecdotasCompanion(
        id: id == null ? const Value.absent() : Value(id),
        estudianteId: Value(est),
        fecha: Value(fecha),
        categoria: const Value('reunion'),
        texto: const Value('Motivo'),
      );

  test('la citación deja un solo evento en la agenda y lo actualiza', () async {
    final (db, cur, est) = await base();
    Future<int> citar(String f, String? h, {int? id}) => db.guardarReunion(
      fila(est, f, id: id),
      DatosReunion(estado: EstadoReunion.citada, hora: h, lugar: 'Aula'),
      titulo: 'Citación: Quispe, Ana',
      cursoId: cur,
    );
    final id = await citar('2027-03-10', '16:00');
    await citar('2027-03-12', '08:30', id: id);
    var ev = (await db.verTodosEventos().first).single;
    expect((ev.fecha, ev.hora, ev.recordar), ('2027-03-12', '08:30', 60));

    // Si lo borró de la agenda y vuelve a guardar, se crea otra vez.
    await db.borrarEvento(ev.id);
    await citar('2027-03-12', null, id: id);
    ev = (await db.verTodosEventos().first).single;
    expect((ev.hora, ev.recordar), (null, 0));

    // El acta conserva el evento; borrar la reunión se lo lleva.
    await db.guardarReunion(
      fila(est, '2027-03-12', id: id),
      const DatosReunion(conversado: 'Hablamos'),
      titulo: '',
      cursoId: cur,
    );
    final d = await db.leerDatosReunion(id);
    expect(
      (d.estado, d.conversado, d.evento),
      (EstadoReunion.hecha, 'Hablamos', ev.id),
    );
    await db.borrarReunion(id);
    expect(await db.verTodosEventos().first, isEmpty);
    expect(await db.verDatosReuniones().first, isEmpty);
    expect(await db.verAnecdotas(reuniones: true).first, isEmpty);
  });

  test('las reuniones de antes cuentan como realizadas', () async {
    final (db, _, est) = await base();
    final id = await db.guardarAnecdota(fila(est, '2026-05-01'));
    final d = await db.leerDatosReunion(id);
    expect(d.estado, EstadoReunion.hecha);
    expect(d.faltaActa('2026-05-01', '2026-06-01'), false);
  });

  test('falta el acta solo cuando la fecha citada ya pasó', () {
    const d = DatosReunion(estado: EstadoReunion.citada);
    expect(d.faltaActa('2027-03-10', '2027-03-11'), true);
    expect(d.faltaActa('2027-03-10', '2027-03-10'), false);
  });

  test('un curso borrado no deja datos de sus reuniones', () async {
    final (db, cur, est) = await base();
    await db.guardarReunion(
      fila(est, '2027-03-10'),
      const DatosReunion(lugar: 'Aula'),
      titulo: '',
      cursoId: cur,
    );
    await db.customStatement('PRAGMA foreign_keys = ON');
    await (db.delete(db.estudiantes)..where((e) => e.id.equals(est))).go();
    await db.limpiarAjustesHuerfanos();
    expect(await db.verDatosReuniones().first, isEmpty);
  });

  test('motivos y acuerdos', () {
    final notas = motivosCitacion[0].$2, faltas = motivosCitacion[1].$2;
    expect(conMotivo('', notas), notas);
    // Una plantilla cambia por otra; lo escrito a mano se queda.
    expect(conMotivo(notas, faltas), faltas);
    expect(
      conMotivo('Peleó en el recreo', faltas),
      'Peleó en el recreo\n$faltas',
    );
    expect(lineasAcuerdos('1. Uno\n\n- Dos\n3) Tres\n2 veces por semana'), [
      'Uno',
      'Dos',
      'Tres',
      '2 veces por semana',
    ]);
  });

  test('los PDF aguantan textos muy largos y datos vacíos', () async {
    await initializeDateFormatting('es_PE');
    for (final largo in [true, false]) {
      final r = ReunionPdf(
        colegio: 'I.E. Prueba',
        curso: 'Química',
        grado: '3.° A',
        estudiante: 'Quispe, Ana',
        fecha: DateTime(2027, 3, 10),
        motivo: largo ? 'motivo ' * 60 : 'Motivo',
        conversado: largo
            ? List.filled(40, 'texto largo ' * 15).join('\n')
            : '',
        acuerdos: largo ? List.filled(30, 'acuerdo ' * 20) : const [],
        vino: largo,
        docente: '',
      );
      for (final b in [await pdfCitacion(r), await pdfActa(r)]) {
        expect(String.fromCharCodes(b.take(4)), '%PDF');
      }
    }
  });
}
