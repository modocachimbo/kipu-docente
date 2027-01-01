import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kipu/data/aviso_familias.dart';
import 'package:kipu/data/database.dart';

Estudiante _e({String? a, String? t, String? a2, String? t2}) => Estudiante(
  id: 1,
  cursoId: 1,
  apellidos: 'QUISPE ROJAS',
  nombres: 'ANA LUCÍA',
  apoderado: a,
  telefono: t,
  apoderado2: a2,
  telefono2: t2,
  desde: 1,
  creado: DateTime(2027),
);

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  test('el primer apoderado con celular', () {
    expect(contactoDe(_e(a: 'Rosa', t: '987 654 321')), (
      nombre: 'Rosa',
      celular: '987654321',
    ));
    expect(contactoDe(_e(a: 'Rosa', a2: 'Luis', t2: '912345678')), (
      nombre: 'Luis',
      celular: '912345678',
    ));
    expect(contactoDe(_e(a: 'Rosa', t: '123')), isNull);
  });

  test('cada mensaje lleva sus nombres', () {
    const t = 'Buen día, {familia}.\n{estudiante} trae su cuaderno.';
    expect(
      mensajePara(t, _e(a: 'Rosa', t: '987654321')),
      'Buen día, Rosa.\nAna trae su cuaderno.',
    );
    expect(
      mensajePara(t, _e(t: '987654321')),
      'Buen día.\nAna trae su cuaderno.',
    );
  });

  test('avisa lo que falta completar', () {
    final t = textoPlantilla(plantillasAviso.first.$2, 'Química', 'Lucía');
    expect(t, contains('familias de Química'));
    expect(t, endsWith('Gracias. Lucía'));
    expect(faltaCompletar(t), ['Día', 'Hora', 'Lugar']);
    expect(
      faltaCompletar('• Día: lunes\n• Hora: 4:00\n• Lugar: aula'),
      isEmpty,
    );
  });

  test('se guarda por curso', () async {
    final db = KipuDb(NativeDatabase.memory());
    addTearDown(db.close);
    await db.guardarAvisoFamilias(
      7,
      const AvisoFamilias(texto: 'Hola', enviados: {3, 5}),
    );
    final a = await db.leerAvisoFamilias(7);
    expect(a.texto, 'Hola');
    expect(a.enviados, {3, 5});
    expect((await db.leerAvisoFamilias(8)).texto, '');
    expect(AvisoFamilias.deTexto('roto').enviados, isEmpty);
  });

  test('mensajes rápidos: el modelo y el del docente', () async {
    final db = KipuDb(NativeDatabase.memory());
    addTearDown(db.close);
    final e = _e(a: 'Rosa', t: '987654321');
    String falta(Map<TipoAviso, String> m) => mensajeRapido(
      m[TipoAviso.falta]!,
      e,
      curso: 'Química',
      docente: 'Lucía',
      fecha: 'viernes 8 de enero',
    );
    expect(
      falta(await db.leerMensajesRapidos()),
      'Buen día, Rosa. Le aviso que Ana faltó a la clase de Química el '
      'viernes 8 de enero. ¿Me puede contar el motivo? Gracias. Lucía',
    );
    await db.guardarMensajesRapidos({
      ...mensajesRapidos,
      TipoAviso.falta: '{estudiante} faltó.',
    });
    final m = await db.leerMensajesRapidos();
    expect(falta(m), 'Ana faltó.');
    expect(m[TipoAviso.tarde], mensajesRapidos[TipoAviso.tarde]);
  });

  test('recuerda a quién avisó y olvida lo más antiguo', () async {
    final db = KipuDb(NativeDatabase.memory());
    addTearDown(db.close);
    for (var i = 0; i < 31; i++) {
      await db.guardarAvisados(1, 'dia-$i', {i});
    }
    expect(await db.leerAvisados(1, 'dia-0'), isEmpty);
    expect(await db.leerAvisados(1, 'dia-30'), {30});
    await db.guardarAvisados(1, 'dia-30', {});
    expect(await db.leerAvisados(1, 'dia-30'), isEmpty);
  });
}
