// Capturas del plan de refuerzo.
// Se generan con: flutter test tool/capturas --update-goldens
import 'dart:io';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:kipu/data/cneb.dart';
import 'package:kipu/data/database.dart';
import 'package:kipu/data/demo.dart';
import 'package:kipu/data/registro.dart';
import 'package:kipu/data/registro_cneb.dart';
import 'package:kipu/main.dart' as app;
import 'package:kipu/screens/registro.dart';
import 'package:kipu/screens/refuerzo_exportar.dart';
import 'package:kipu/data/refuerzo.dart';
import 'package:kipu/theme.dart';

Widget _app(Widget home) => MaterialApp(
  debugShowCheckedModeBanner: false,
  theme: kipuTema(),
  locale: const Locale('es', 'PE'),
  supportedLocales: const [Locale('es', 'PE')],
  localizationsDelegates: const [
    GlobalMaterialLocalizations.delegate,
    GlobalWidgetsLocalizations.delegate,
    GlobalCupertinoLocalizations.delegate,
  ],
  home: home,
);

void main() {
  setUpAll(() async {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    await initializeDateFormatting('es_PE');
    final f = FontLoader('Outfit');
    for (final n in ['Regular', 'Medium', 'SemiBold', 'Bold', 'ExtraBold']) {
      f.addFont(rootBundle.load('assets/fonts/Outfit-$n.ttf'));
    }
    await f.load();
  });

  Future<void> esperar(WidgetTester t, [int veces = 14]) async {
    for (var i = 0; i < veces; i++) {
      await t.runAsync(() => Future.delayed(const Duration(milliseconds: 40)));
      await t.pump(const Duration(milliseconds: 100));
    }
  }

  Future<CursoConColegio> abrir(
    WidgetTester t,
    Size tam,
    double dpr, {
    String colegio = 'I.E. Nikola Tesla',
    int periodo = 1,
    bool numeros = false,
  }) async {
    debugDisableShadows = false;
    t.view.physicalSize = tam * dpr;
    t.view.devicePixelRatio = dpr;
    addTearDown(t.view.reset);
    late CursoConColegio curso;
    await t.runAsync(() async {
      app.db = KipuDb(NativeDatabase.memory());
      await cargarDatosDeEjemplo(app.db);
      final cursos = await app.db.verCursos().first;
      curso = cursos.firstWhere((c) => c.colegio.nombre == colegio);
      await app.db.guardarPeriodoRegistro(curso.curso.id, periodo);
      if (numeros) {
        final m = await app.db.leerModeloRegistro(curso.curso.id);
        await app.db.guardarModeloRegistro(
          curso.curso.id,
          m.copiar(escala: 'vigesimal'),
        );
        final ests = await app.db.verEstudiantes(curso.curso.id).first;
        for (final (i, c) in ['indaga', 'explica', 'disena'].indexed) {
          await app.db.ponerLogros(periodo, c, {
            for (final (k, e) in ests.indexed) e.id: '${9 + (k * 5 + i) % 12}',
          });
        }
      }
    });
    await t.pumpWidget(_app(RegistroCurso(datos: curso)));
    await esperar(t, 20);
    return curso;
  }

  Future<void> foto(WidgetTester t, String nombre) async {
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('refuerzo-$nombre.png'),
    );
    debugDisableShadows = true;
  }

  Future<void> cerrar(WidgetTester t) async {
    debugDisableShadows = true;
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 1));
  }

  for (final (n, tam, dpr) in [
    ('pc', const Size(1440, 900), 1.5),
    ('celular', const Size(390, 844), 2.0),
  ]) {
    for (final (tipo, colegio) in [
      ('cneb', 'I.E. Nikola Tesla'),
      ('libre', null),
    ]) {
      testWidgets('plan $tipo $n', (t) async {
        final nombre =
            colegio ??
            (await t.runAsync(() async {
              final d = KipuDb(NativeDatabase.memory());
              await cargarDatosDeEjemplo(d);
              final l = await d.verCursos().first;
              await d.close();
              return l
                  .firstWhere((c) => c.colegio.nombre != 'I.E. Nikola Tesla')
                  .colegio
                  .nombre;
            }))!;
        final curso = await abrir(t, tam, dpr, colegio: nombre);
        await t.tap(find.byTooltip('Más opciones'));
        await esperar(t, 6);
        await foto(t, 'menu-$tipo-$n');
        debugDisableShadows = false;
        await t.tap(find.text('Plan de refuerzo'));
        await esperar(t, 6);
        expect(t.takeException(), isNull);
        await foto(t, '$tipo-$n');
        debugDisableShadows = false;
        // Lo que se escribe se guarda solo.
        final campo = find.byType(TextField).last;
        await t.ensureVisible(campo);
        await t.enterText(campo, 'Martes, 2:00 p. m.');
        await t.pump(const Duration(seconds: 1));
        await esperar(t, 4);
        await foto(t, '$tipo-abajo-$n');
        await t.runAsync(() async {
          final a = await app.db.leerRefuerzo(curso.curso.id, 1);
          expect(a.values.single.cuando, 'Martes, 2:00 p. m.');
          expect(a.values.single.meta, isNull);
        });
        await cerrar(t);
      });
    }
  }

  testWidgets('angosto: nada se sale', (t) async {
    await abrir(t, const Size(320, 640), 1);
    await t.tap(find.byTooltip('Más opciones'));
    await esperar(t, 6);
    await t.ensureVisible(find.text('Plan de refuerzo'));
    await t.tap(find.text('Plan de refuerzo'));
    await esperar(t, 6);
    expect(find.text('Meta'), findsOneWidget);
    expect(t.takeException(), isNull);
    await cerrar(t);
  });

  // El PDF queda en /tmp/refuerzo.pdf para mirarlo.
  testWidgets('pdf', (t) async {
    await t.runAsync(() async {
      final d = KipuDb(NativeDatabase.memory());
      await cargarDatosDeEjemplo(d);
      final c = (await d.verCursos().first).first;
      final l = await d.verEstudiantes(c.curso.id).first;
      final b = await pdfRefuerzo(
        curso: '${c.curso.nombre} · 3.° A',
        colegio: c.colegio.nombre,
        periodo: 'I Bimestre',
        docente: 'Lucía Ramos',
        grupos: [
          for (final (i, x) in ['indaga', 'explica'].indexed)
            (
              codigo: 'C${i + 1}',
              titulo: competenciaPorId(x)!.nombre,
              color: [const Color(0xFF2F7BFF), const Color(0xFF0FA47F)][i],
              meta: metaRefuerzo(x, 'Secundaria'),
              actividades: actividadesRefuerzo(x, 'Secundaria'),
              cuando: i == 0 ? 'Martes y jueves, 2:00 p. m.' : '',
              estudiantes: [
                for (final (k, e) in l.take(5 + i).indexed)
                  EnRefuerzo(e, k < 2 ? 'C' : 'B', inicio: k < 2),
              ],
            ),
        ],
      );
      File('/tmp/refuerzo.pdf').writeAsBytesSync(b);
    });
  });
}
