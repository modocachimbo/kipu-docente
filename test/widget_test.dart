import 'package:excel/excel.dart' show Excel, TextCellValue;
import 'package:flutter_test/flutter_test.dart';
import 'package:kipu/data/registro.dart';
import 'package:kipu/data/paises.dart';
import 'package:kipu/screens/estudiantes.dart';
import 'package:kipu/screens/registro.dart';

void main() {
  test('separa "APELLIDOS, Nombres"', () {
    expect(separarNombre('QUISPE MAMANI, Luz'), ('QUISPE MAMANI', 'Luz'));
    expect(separarNombre('RIVERA DÍAZ\tLuna'), ('RIVERA DÍAZ', 'Luna'));
    expect(separarNombre('   '), isNull);
  });

  test('apellido corto para el celular', () {
    expect(apellidoCorto('DE LA CRUZ MAMANI'), 'de la Cruz M.');
    expect(apellidoCorto('CASTILLO DE LA CRUZ'), 'Castillo C.');
    expect(apellidoCorto('QUISPE'), 'Quispe');
  });

  test('la plantilla de Excel se vuelve a leer, sin su fila de ejemplo', () {
    expect(leerExcel(plantillaExcel()), isEmpty);
    final x = Excel.decodeBytes(plantillaExcel());
    x.tables.values.first.appendRow([
      for (final t in ['RIVERA DÍAZ', 'Luna', '70000001', 'Ana', '987654321'])
        TextCellValue(t),
    ]);
    final filas = leerExcel(x.encode()!);
    expect(filas, hasLength(1));
    expect(filas.first.apellidos, 'RIVERA DÍAZ');
    expect(filas.first.nombres, 'Luna');
    expect(filas.first.telefono, '987654321');
  });

  test('lista pegada: numeración, columnas de SIAGIE y títulos', () {
    final r = leerLista(
      'APELLIDOS Y NOMBRES\n'
      '1. QUISPE MAMANI, Luz\n'
      '2\tRIVERA DÍAZ\tLuna\t70000001\n'
      '3\tROJAS\tPAZ\tAna María\n'
      '\n'
      'TORRES VEGA',
    );
    expect(
      [for (final f in r) (f.apellidos, f.nombres, f.dni)],
      [
        ('QUISPE MAMANI', 'Luz', null),
        ('RIVERA DÍAZ', 'Luna', '70000001'),
        ('ROJAS PAZ', 'Ana María', null),
        ('TORRES VEGA', '', null),
      ],
    );
  });

  test('media de la columna según la escala', () {
    final e = {for (final x in peru.escalas) x.id: x};
    expect(mediaColumna(['15', '14', '16'], e['vigesimal']), '15,0');
    expect(mediaColumna(['A', 'B', 'A', 'AD'], e['cneb']), 'A');
    expect(
      mediaColumna(['Logrado', 'No logrado', 'Logrado'], e['logrado']),
      '2 de 3',
    );
    expect(mediaColumna([], e['vigesimal']), isNull);
  });
}
