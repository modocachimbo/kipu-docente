import 'package:drift/native.dart';
import 'package:flutter/material.dart' show Color;
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:kipu/data/cneb.dart';
import 'package:kipu/data/database.dart';
import 'package:kipu/data/instrumentos.dart' show nivelesEducativos;
import 'package:kipu/data/paises.dart';
import 'package:kipu/data/refuerzo.dart';
import 'package:kipu/screens/refuerzo_exportar.dart';

final _escalas = {for (final e in peru.escalas) e.id: e};
final _letras = _escalas['cneb']!, _veinte = _escalas['vigesimal']!;

Estudiante _est(int id) => Estudiante(
  id: id,
  cursoId: 1,
  nombres: 'Ana $id',
  apellidos: 'Quispe $id',
  desde: 1,
  creado: DateTime(2026),
);

RegistroColumna _col(int id, String codigo, {String? tema}) => RegistroColumna(
  id: id,
  cursoId: 1,
  periodo: 1,
  orden: id,
  codigo: codigo,
  tema: tema,
  tipo: 'nota',
  enEquipo: false,
  fijada: false,
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final ests = [for (var i = 1; i <= 5; i++) _est(i)];

  test('agrupa por competencia a quienes tienen C y luego B', () {
    final comps = [competenciaPorId('indaga')!, competenciaPorId('explica')!];
    final notas = {
      'indaga': {1: 'AD', 2: 'B', 3: 'C', 4: 'A'},
      'explica': {1: 'A', 2: 'AD'},
    };
    final l = gruposPorCompetencia(
      competencias: comps,
      codigos: const {'indaga': 'C1', 'explica': 'C2'},
      nivelEducativo: 'Secundaria',
      estudiantes: ests,
      escala: _letras,
      nivel: (c, e) => notas[c.id]?[e.id],
    );
    // Sin nadie que lo necesite, la competencia no forma grupo.
    expect(l.map((g) => g.id), ['indaga']);
    expect(l.single.estudiantes.map((e) => e.estudiante.id), [3, 2]);
    expect(l.single.estudiantes.map((e) => e.inicio), [true, false]);
    expect(l.single.meta, startsWith('Al terminar, cada estudiante podrá '));
  });

  test('agrupa por evaluación en el registro libre, de 0 a 20', () {
    final notas = {1: '08', 2: '10', 3: '11', 4: '17', 5: null};
    final l = gruposPorEvaluacion(
      columnas: [
        _col(7, 'F1', tema: 'Fracciones'),
        _col(8, 'F2'),
      ],
      estudiantes: ests,
      escalaDe: (_) => _veinte,
      nota: (c, e) => c.id == 7 ? notas[e.id] : '20',
    );
    expect(l.single.id, 'col_7');
    expect(l.single.titulo, 'Fracciones');
    final inicio = {
      for (final e in l.single.estudiantes) e.estudiante.id: e.inicio,
    };
    expect(inicio[1], true);
    expect(inicio[2], true);
    expect(inicio.containsKey(4), false);
    expect(inicio.containsKey(5), false);
  });

  test('todas las competencias tienen actividades propias', () {
    final general = actividadesRefuerzo('no-existe', 'Primaria');
    for (final nivel in nivelesEducativos) {
      for (final c in competenciasCneb) {
        final a = actividadesRefuerzo(c.id, nivel);
        expect(a, hasLength(3), reason: c.id);
        expect(a, isNot(general), reason: '${c.id} en $nivel');
        // La meta se entiende sola.
        expect(
          metaRefuerzo(c.id, nivel),
          isNot(contains(RegExp(r'\b(es[ao]s|avances)\b'))),
        );
      }
    }
  });

  test('los cambios se guardan por curso y periodo', () async {
    final db = KipuDb(NativeDatabase.memory());
    addTearDown(db.close);
    await db.guardarRefuerzo(1, 1, {
      'indaga': const AjusteRefuerzo(
        meta: 'Mi meta',
        cuando: 'Lunes',
        fuera: {3},
        incluido: false,
      ),
    });
    await db.guardarRefuerzo(1, 2, {
      'indaga': const AjusteRefuerzo(actividades: 'Una\nDos'),
    });
    final a = (await db.leerRefuerzo(1, 1))['indaga']!;
    expect(a.meta, 'Mi meta');
    expect(a.actividades, isNull);
    expect(a.cuando, 'Lunes');
    expect(a.fuera, {3});
    expect(a.incluido, false);
    expect((await db.leerRefuerzo(1, 2))['indaga']!.actividades, 'Una\nDos');
    expect(await db.leerRefuerzo(2, 1), isEmpty);
    // Volver a lo de Kipu no deja nada guardado.
    await db.guardarRefuerzo(1, 1, {'indaga': const AjusteRefuerzo()});
    expect(await db.leerRefuerzo(1, 1), isEmpty);
  });

  test('el PDF aguanta grupos grandes y textos largos', () async {
    await initializeDateFormatting('es_PE');
    final b = await pdfRefuerzo(
      curso: 'Química · 3.° A',
      colegio: 'I.E. Prueba',
      periodo: 'I Bimestre',
      docente: '',
      grupos: [
        (
          codigo: 'C1',
          titulo: competenciaPorId('explica')!.nombre,
          color: const Color(0xFF2F7BFF),
          meta: 'meta larga ' * 27,
          actividades: ['actividad larga ' * 28, 'actividad larga ' * 28],
          cuando: '',
          estudiantes: [
            for (var i = 1; i <= 60; i++)
              EnRefuerzo(_est(i), 'C', inicio: true),
          ],
        ),
      ],
    );
    expect(String.fromCharCodes(b.take(4)), '%PDF');
  });
}
