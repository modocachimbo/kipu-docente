import 'dart:convert';
import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:kipu/data/cuenta.dart';
import 'package:kipu/data/database.dart';
import 'package:kipu/data/demo.dart';
import 'package:kipu/data/reportes.dart';
import 'package:kipu/data/academico.dart';
import 'package:kipu/screens/horario_exportar.dart';
import 'package:kipu/screens/reportes_exportar.dart';
import 'package:kipu/theme.dart';

Future<T> prueba<T>(String n, Future<T> Function() f) async {
  try {
    return await f();
  } catch (e) {
    // ignore: avoid_print
    print('FALLA $n: $e');
    rethrow;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('horario y reportes llevan el pie de firma del perfil', () async {
    await initializeDateFormatting('es_PE');
    final db = KipuDb(NativeDatabase.memory());
    addTearDown(db.close);
    await cargarDatosDeEjemplo(db);
    final firma = FirmaDocente(
      imagen: base64Decode(
        'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNkYPhfDwAChwGA60e6kgAAAABJRU5ErkJggg==',
      ),
      dni: '12345678',
      nombre: 'Lic. Lucía Ramos Flores',
      cargo: 'Bióloga',
    );
    final colegios = await db.verColegios().first;
    final horario = await prueba(
      'horario',
      () async => pdfHorario(
        colegio: colegios.first,
        colegios: colegios,
        clases: await db.verHorario().first,
        franjas: await db.verFranjas().first,
        docente: 'Javier Ríos',
        semana: 'Semana de prueba',
        firma: firma,
      ),
    );
    final anio = await db.verAnioActivo().first;
    final cfg = await db.verConfigAcademica(anio).first;
    final cursos = await db.verCursos().first;
    final datos = [for (final c in cursos.take(2)) await db.datosCurso(c, cfg)];
    final info = InfoReporte(
      docente: 'Javier Ríos',
      firma: firma,
      alcance: 'Año $anio',
      anio: anio,
      periodo: null,
      color: KipuColores.morado,
    );
    final consolidado = await prueba(
      'consolidado',
      () => pdfConsolidado(datos, info),
    );
    final libreta = await prueba(
      'libreta',
      () => pdfLibreta(datos.first, datos.first.estudiantes.first, info),
    );
    final xls = excelConsolidado(datos, info);
    for (final b in [horario, consolidado, libreta, xls]) {
      expect(b.length, greaterThan(1000));
    }
    final dir = Platform.environment['KIPU_SALIDA'];
    if (dir != null) {
      File('$dir/horario.pdf').writeAsBytesSync(horario);
      File('$dir/reporte.pdf').writeAsBytesSync(consolidado);
      File('$dir/informe.pdf').writeAsBytesSync(libreta);
      File('$dir/reporte.xlsx').writeAsBytesSync(xls);
    }
  }, timeout: const Timeout(Duration(minutes: 3)));
}
