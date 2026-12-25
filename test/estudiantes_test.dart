import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kipu/data/database.dart';
import 'package:kipu/data/demo.dart';
import 'package:kipu/main.dart' as app;
import 'package:kipu/screens/estudiantes.dart';

FilaExcel _fila(String a, String n, [String? dni]) =>
    (apellidos: a, nombres: n, dni: dni, apoderado: null, telefono: null);

void main() {
  setUp(() async {
    app.db = KipuDb(NativeDatabase.memory());
    await cargarDatosDeEjemplo(app.db);
  });
  tearDown(() => app.db.close());

  test('importar dos veces la misma lista no repite estudiantes', () async {
    final id = (await app.db.verCursos().first).first.curso.id;
    final lista = [
      _fila('ZAVALA RÍOS', 'José', '70000001'),
      _fila('ZÚÑIGA PAZ', 'Ana'),
    ];
    expect(await agregarEstudiantes(id, 1, lista), (nuevos: 2, repetidos: 0));
    expect(
      await agregarEstudiantes(id, 1, [
        _fila('Zavala  Rios', 'Jose'), // sin tildes ni DNI
        _fila('ZUÑIGA PAZ', 'Ana', '70000002'), // ahora con DNI
        _fila('ZAVALA RÍOS', 'José', '70000009'), // homónimo, otro DNI
      ]),
      (nuevos: 1, repetidos: 2),
    );
  });
}
