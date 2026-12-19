import 'dart:io';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:kipu/data/academico.dart';
import 'package:kipu/data/database.dart';
import 'package:kipu/data/demo.dart';
import 'package:kipu/data/reportes.dart';
import 'package:kipu/screens/apoyo_exportar.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  test('el PDF de «Necesitan apoyo» sale por colegio', () async {
    await initializeDateFormatting('es_PE');
    final db = KipuDb(NativeDatabase.memory());
    await cargarDatosDeEjemplo(db);
    final anio = await db.verAnioActivo().first;
    final cfg = await db.verConfigAcademica(anio).first;
    final r = <Riesgo>[];
    for (final c in await db.verCursos().first) {
      r.addAll(enRiesgo(await db.datosCurso(c, cfg), null, anio));
    }
    expect(r, isNotEmpty);
    final colegio = r.first.curso.curso.colegio.nombre;
    final solo = [
      for (final x in r)
        if (x.curso.curso.colegio.nombre == colegio) x,
    ];
    final pdf = await pdfApoyo(
      lista: solo,
      filtro: colegio,
      docente: 'Lucía Ramos',
      anio: anio,
      hoy: DateTime(2026, 12, 18),
    );
    expect(pdf.length, greaterThan(1000));
    File('/tmp/apoyo.pdf').writeAsBytesSync(pdf);
    await db.close();
  });
}
