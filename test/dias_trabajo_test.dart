import 'package:drift/drift.dart' show Value, driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:kipu/data/academico.dart';
import 'package:kipu/data/database.dart';
import 'package:kipu/data/diario_db.dart';
import 'package:kipu/data/dias_trabajo.dart';
import 'package:kipu/screens/dias_trabajo_exportar.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  test('horas escritas de varias formas', () {
    expect(leerHoras('4'), 240);
    expect(leerHoras('4,5'), 270);
    expect(leerHoras('4:30'), 270);
    expect(leerHoras('25'), isNull);
    expect(leerHoras('cuatro'), isNull);
    expect(textoMinutos(270), '4 h 30 min');
    expect(textoMinutos(45), '45 min');
    expect(textoMinutos(120), '2 h');
  });

  test('salen de la asistencia y lo puesto a mano manda', () async {
    await initializeDateFormatting('es_PE');
    final db = KipuDb(NativeDatabase.memory());
    addTearDown(db.close);
    Future<int> colegio(String n) =>
        db.into(db.colegios).insert(ColegiosCompanion.insert(nombre: n));
    Future<int> curso(int col) => db
        .into(db.cursos)
        .insert(
          CursosCompanion.insert(
            colegioId: col,
            nivel: 'Secundaria',
            grado: '3.°',
            seccion: 'A',
            nombre: 'Química',
            anio: const Value(2026),
          ),
        );
    final a = await colegio('A'), b = await colegio('B');
    final ca = await curso(a), cb = await curso(b);
    final est = await db.guardarEstudiante(
      EstudiantesCompanion.insert(
        cursoId: ca,
        apellidos: 'Quispe',
        nombres: 'Ana',
      ),
    );
    final base = await db.verConfigAcademica(2026).first;
    await db.guardarConfigAcademica(
      ConfigAcademica(
        anio: 2026,
        pais: base.pais,
        tipoPeriodo: base.tipoPeriodo,
        periodos: const [
          Periodo('1.° bimestre', inicio: '2026-08-03', fin: '2026-08-28'),
        ],
        escalas: base.escalas,
        escalaPorDefecto: base.escalaPorDefecto,
      ),
    );
    // Lunes y martes, 90 minutos en A.
    for (final d in [1, 2]) {
      await db.ponerClase(ca, d, '08:00', '09:30');
    }
    await db.marcarAsistencia(est, '2026-08-03', 'F');
    await db.guardarClaseDiario(
      ClasesDiarioCompanion.insert(
        cursoId: cb,
        fecha: '2026-08-05',
        trabajado: 'Tabla periódica',
      ),
    );
    // Un martes sin clases en todos los colegios.
    await db.guardarEvento(
      EventosCompanion.insert(
        fecha: '2026-08-11',
        titulo: 'Aniversario',
        tipo: const Value('feriado'),
      ),
    );
    Future<Map<String, DiaTrabajo>> ver(int col) async => {
      for (final d
          in (await db
              .verDiasTrabajo(
                DateTime(2026, 8),
                DateTime(2026, 8, 31),
                hoy: DateTime(2026, 8, 18),
              )
              .first)[col]!)
        d.fecha: d,
    };
    var m = await ver(a);
    expect(m, hasLength(31));
    expect(m['2026-08-03']!.trabajado, isTrue);
    expect(m['2026-08-03']!.minutos, 90);
    expect(m['2026-08-05']!.trabajado, isFalse);
    expect((await ver(b))['2026-08-05']!.trabajado, isTrue);
    // El 11 fue sin clases, el 18 es hoy y los demás no tienen registro.
    expect(
      [
        for (final d in m.values)
          if (d.porConfirmar) d.fecha,
      ],
      ['2026-08-04', '2026-08-10', '2026-08-17'],
    );

    await db.marcarTrabajo(
      a,
      '2026-08-04',
      const MarcaDia(trabajo: true, minutos: 180, nota: 'Reemplazo'),
    );
    await db.marcarTrabajo(a, '2026-08-03', const MarcaDia(trabajo: false));
    await db.marcarTrabajo(a, '2026-08-10', const MarcaDia(trabajo: false));
    m = await ver(a);
    expect(
      [
        for (final d in m.values)
          if (d.trabajado) d.fecha,
      ],
      ['2026-08-04'],
    );
    expect(m['2026-08-04']!.minutos, 180);
    expect(m['2026-08-10']!.porConfirmar, isFalse);
    // Quitar la marca vuelve a lo registrado.
    await db.marcarTrabajo(a, '2026-08-03', const MarcaDia());
    m = await ver(a);
    expect(m['2026-08-03']!.trabajado, isTrue);

    final pdf = await pdfDiasTrabajo(
      colegio: 'A',
      mes: DateTime(2026, 8),
      dias: m.values.toList(),
      docente: 'Lucía Ramos',
    );
    expect(pdf.length, greaterThan(1000));
  });
}
