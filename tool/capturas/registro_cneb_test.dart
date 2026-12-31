// Capturas del registro CNEB (por competencias).
// Se generan con: flutter test tool/capturas --update-goldens
import 'dart:io';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:kipu/data/academico.dart';
import 'package:kipu/data/columnas_db.dart';
import 'package:kipu/data/database.dart';
import 'package:kipu/data/demo.dart';
import 'package:kipu/data/instrumentos.dart';
import 'package:kipu/data/modelos_conclusion.dart';
import 'package:kipu/data/registro.dart';
import 'package:kipu/data/registro_cneb.dart';
import 'package:kipu/main.dart' as app;
import 'package:kipu/screens/cursos.dart';
import 'package:kipu/screens/registro.dart';
import 'package:kipu/screens/registro_cneb_exportar.dart';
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
      matchesGoldenFile('cneb-$nombre.png'),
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
    testWidgets('tabla $n', (t) async {
      await abrir(t, tam, dpr);
      await foto(t, 'tabla-$n');
      await cerrar(t);
    });

    testWidgets('resumen $n', (t) async {
      await abrir(t, tam, dpr);
      await t.tap(find.text('Resumen'));
      await esperar(t, 4);
      await foto(t, 'resumen-$n');
      await cerrar(t);
    });

    testWidgets('anio $n', (t) async {
      await abrir(t, tam, dpr);
      await t.tap(find.text('Año'));
      await esperar(t, 4);
      await foto(t, 'anio-$n');
      await cerrar(t);
    });

    testWidgets('sugerencias $n', (t) async {
      await abrir(t, tam, dpr, periodo: 4);
      await foto(t, 'sugerencias-$n');
      await cerrar(t);
    });

    testWidgets('nivel de logro $n', (t) async {
      await abrir(t, tam, dpr);
      await t.tap(find.textContaining('C2').first);
      await esperar(t, 4);
      if (n == 'celular') {
        await t.drag(find.text('F2'), const Offset(-400, 0));
        await esperar(t, 4);
      }
      await foto(t, 'conclusiones-$n');
      debugDisableShadows = false;
      // Un estudiante en inicio, que ya tiene su conclusión.
      await t.tap(find.textContaining('Reconoce las ideas').first);
      await esperar(t, 4);
      expect(find.text('Evidencias del periodo'), findsOneWidget);
      await foto(t, 'logro-$n');
      debugDisableShadows = false;
      await t.runAsync(
        () => app.db.guardarModelosPropios(const [
          ModeloPropio(
            3,
            '',
            '{nombre} necesita reforzar los temas del bimestre. Se recomienda '
                'asistir al refuerzo escolar los martes.',
          ),
        ]),
      );
      await t.ensureVisible(find.text('Usar un modelo'));
      await t.tap(find.text('Usar un modelo'));
      await esperar(t, 6);
      expect(find.textContaining('Modelos para'), findsOneWidget);
      await foto(t, 'modelos-conclusion-$n');
      // El modelo queda en el cuadro, listo para cambiarlo.
      expect(find.textContaining('Ariana necesita reforzar'), findsOneWidget);
      // Lo escrito pasa a «Mis modelos», y se puede deshacer.
      await t.tap(find.text('Guardar lo que escribí'));
      await esperar(t, 6);
      expect(find.byTooltip('Borrar este modelo'), findsNWidgets(2));
      await t.tap(find.text('Deshacer'));
      await esperar(t, 6);
      expect(find.byTooltip('Borrar este modelo'), findsOneWidget);
      final uno = find.textContaining('está empezando a desarrollar');
      await t.ensureVisible(uno);
      await esperar(t, 2);
      final texto = t.widget<Text>(uno).data!;
      await t.tap(uno);
      await esperar(t, 6);
      final campo = t.widget<TextField>(find.byKey(const Key('conclusion')));
      expect(campo.controller!.text, texto);
      await cerrar(t);
    });

    testWidgets('conclusiones del salón $n', (t) async {
      final c = await abrir(t, tam, dpr);
      await t.tap(find.textContaining('C2').first);
      await esperar(t, 4);
      final llenar = find.byTooltip('Llenar para todo el salón');
      await t.ensureVisible(llenar);
      await esperar(t, 3);
      await t.tap(llenar);
      await esperar(t, 8);
      await foto(t, 'salon-$n');
      debugDisableShadows = false;
      // Se quita uno, se cambia otro y se guardan juntos.
      await t.tap(find.byTooltip('No ponerle conclusión').first);
      await t.pump();
      final campo = find.byType(TextField).at(n == 'pc' ? 1 : 0);
      final antes = t.widget<TextField>(find.byType(TextField).last);
      expect(antes.controller!.text, isNotEmpty);
      await t.tap(find.byTooltip('Usar otro modelo').first);
      await t.pump();
      expect(campo, findsOneWidget);
      final guardar = find.textContaining(RegExp(r'^Guardar \d+ concl'));
      final cuantas = int.parse(t.widget<Text>(guardar).data!.split(' ')[1]);
      Future<int> hay() async => (await t.runAsync(
        () => app.db.verConclusiones(c.curso.id, 1).first,
      ))!['explica']!.length;
      final habia = await hay();
      await t.ensureVisible(guardar);
      await esperar(t, 3);
      await t.tap(guardar);
      await esperar(t, 10);
      expect(await hay(), habia + cuantas);
      await foto(t, 'salon-listo-$n');
      await t.tap(find.text('Deshacer'));
      await esperar(t, 6);
      expect(await hay(), habia);
      await cerrar(t);
    });

    testWidgets('insertar y quitar la conclusión $n', (t) async {
      await abrir(t, tam, dpr);
      await t.tap(find.textContaining('C2').first);
      await esperar(t, 4);
      final quitar = find.byTooltip('Quitar la columna de conclusión');
      await t.ensureVisible(quitar);
      await esperar(t, 4);
      await t.tap(quitar);
      await esperar(t, 8);
      expect(find.text('Conclusión descriptiva'), findsNothing);
      ScaffoldMessenger.of(t.element(find.text('Resumen'))).clearSnackBars();
      final mas = find.byTooltip(
        'Insertar la columna de conclusión descriptiva',
      );
      await t.ensureVisible(mas);
      await esperar(t, 8);
      await foto(t, 'sin-conclusion-$n');
      await t.tap(mas);
      await esperar(t, 8);
      expect(find.text('Conclusión descriptiva'), findsOneWidget);
      await cerrar(t);
    });

    testWidgets('modelo $n', (t) async {
      await abrir(t, tam, dpr, colegio: 'Elite School');
      await t.tap(find.byTooltip('Más opciones').last);
      await esperar(t, 4);
      await t.tap(find.text('Modelo de registro'));
      await esperar(t, 6);
      await t.tap(find.text('Registro CNEB'));
      await esperar(t, 4);
      await foto(t, 'modelo-$n');
      // Guardar cambia el registro al momento, y la descarga abre su ventana.
      await t.ensureVisible(find.text('Guardar'));
      await t.tap(find.text('Guardar'));
      await esperar(t, 10);
      expect(find.text('Resumen'), findsOneWidget);
      await t.tap(find.text('Resumen'));
      await esperar(t, 4);
      await t.tap(
        n == 'pc'
            ? find.text('Descargar')
            : find.byTooltip('Descargar registro'),
      );
      await esperar(t, 110);
      expect(find.text('Descargar registro'), findsWidgets);

      await foto(t, 'descarga-$n');
      await cerrar(t);
    });
  }

  testWidgets('numeros pc', (t) async {
    await abrir(t, const Size(1440, 900), 1.5, numeros: true);
    await foto(t, 'numeros-pc');
    await cerrar(t);
  });

  testWidgets('nueva evidencia celular', (t) async {
    await abrir(t, const Size(390, 844), 2);
    await t.tap(find.byTooltip('Nueva evidencia de C1'));
    await esperar(t, 6);
    await foto(t, 'columna-celular');
    await cerrar(t);
  });

  testWidgets('angosto: nada se sale', (t) async {
    await abrir(t, const Size(320, 640), 1);
    for (final p in ['Todas', 'Resumen', 'Año']) {
      await t.tap(find.text(p));
      await esperar(t, 3);
      expect(t.takeException(), isNull);
    }
    await cerrar(t);
  });

  testWidgets('datos del colegio para el encabezado', (t) async {
    debugDisableShadows = false;
    t.view.physicalSize = const Size(390, 1000) * 2;
    t.view.devicePixelRatio = 2;
    addTearDown(t.view.reset);
    await t.runAsync(() async => app.db = KipuDb(NativeDatabase.memory()));
    await t.pumpWidget(
      _app(
        Scaffold(
          body: Builder(
            builder: (c) => TextButton(
              onPressed: () => crearColegio(c),
              child: const Text('abrir'),
            ),
          ),
        ),
      ),
    );
    await t.tap(find.text('abrir'));
    await esperar(t);
    await t.enterText(find.byType(TextFormField).first, 'I.E. Prueba');
    await t.ensureVisible(find.text('Código modular'));
    await t.enterText(find.widgetWithText(TextFormField, 'UGEL'), '09 Huaura');
    await esperar(t, 4);
    await foto(t, 'colegio-celular');
    await t.ensureVisible(find.text('Crear colegio'));
    await t.tap(find.text('Crear colegio'));
    await esperar(t, 20);
    await cerrar(t);
    await t.runAsync(() async {
      final c = (await app.db.verColegios().first).single;
      expect((await app.db.leerOficiales(c.id)).ugel, '09 Huaura');
    });
  });

  for (final (n, tam, dpr) in [
    ('pc', const Size(1440, 900), 1.5),
    ('celular', const Size(390, 844), 2.0),
  ]) {
    testWidgets('empezar un bimestre $n', (t) async {
      debugDisableShadows = false;
      t.view.physicalSize = tam * dpr;
      t.view.devicePixelRatio = dpr;
      addTearDown(t.view.reset);
      late CursoConColegio curso;
      await t.runAsync(() async {
        app.db = KipuDb(NativeDatabase.memory());
        await cargarDatosDeEjemplo(app.db);
        curso = (await app.db.verCursos().first).firstWhere(
          (c) => c.colegio.nombre == 'I.E. Nikola Tesla',
        );
        await app.db.guardarPeriodoRegistro(curso.curso.id, 1);
        for (final c in await app.db.verColumnas(curso.curso.id, 1).first) {
          await app.db.borrarColumna(c.id);
        }
        for (final x in ['indaga', 'explica', 'disena']) {
          await app.db.ponerLogros(1, x, {
            for (final e in await app.db.verEstudiantes(curso.curso.id).first)
              e.id: null,
          });
        }
      });
      await t.pumpWidget(_app(RegistroCurso(datos: curso)));
      await esperar(t, 20);
      await foto(t, 'empezar-$n');
      await t.tap(find.textContaining('Indaga mediante').last);
      await esperar(t, 6);
      expect(find.text('¿Qué competencia trabajas primero?'), findsNothing);
      await t.ensureVisible(find.text('Competencia'));
      await t.tap(find.text('Competencia'));
      await esperar(t, 6);
      await foto(t, 'agregar-$n');
      final t2 = find.textContaining('Gestiona su aprendizaje');
      await t.ensureVisible(t2.last);
      await t.tap(t2.last);
      await esperar(t, 6);
      await t.runAsync(() async {
        final m = await app.db.leerModeloRegistro(curso.curso.id);
        expect(m.abiertas[1], ['indaga', 'autonomo']);
      });
      await cerrar(t);
    });
  }

  // Las descargas quedan en /tmp/cneb para mirarlas.
  testWidgets('descargas', (t) async {
    await t.runAsync(() async {
      app.db = KipuDb(NativeDatabase.memory());
      await cargarDatosDeEjemplo(app.db);
      final db = app.db;
      final c = (await db.verCursos().first).firstWhere(
        (c) => c.colegio.nombre == 'I.E. Nikola Tesla',
      );
      final config = await db
          .verAnioActivo()
          .asyncExpand(db.verConfigAcademica)
          .first;
      final esc = {for (final e in config.escalas) e.id: e};
      final m = await db.leerModeloRegistro(c.curso.id);
      final r = ReporteCneb(
        colegio: c.colegio.nombre,
        curso: c.curso,
        docente: 'Lucía Ramos',
        alcance: 'Año completo',
        competencias: m.lista,
        tonos: {
          for (final (i, x) in m.lista.indexed)
            x.id: const [
              Color(0xFF2F7BFF),
              Color(0xFF0FA47F),
              Color(0xFFF07A1A),
              Color(0xFF5A6B95),
              Color(0xFF9A6B2F),
            ][i % 5],
        },
        escala: esc[m.escala]!,
        escalaDe: (c) => esc[c.escala],
        oficiales: const DatosOficiales(
          dre: 'Lima Provincias',
          ugel: '09 Huaura',
          codigo: '0123456',
        ),
        hojas: [
          for (var p = 1; p <= 4; p++)
            HojaCneb(
              periodo: '$p.° bimestre',
              estudiantes: (await db.verEstudiantes(c.curso.id).first)
                ..sort((a, b) => claveOrden(a).compareTo(claveOrden(b))),
              evidencias: repartirPorCompetencia(
                m.lista,
                await db.verColumnas(c.curso.id, p).first,
                await db.verConfigsColumnas().first,
                const <int, Instrumento>{},
              ).evidencias,
              notas: await db.verNotasRegistro(c.curso.id, p).first,
              logros: await db.verLogros(c.curso.id, p).first,
              conclusiones: await db.verConclusiones(c.curso.id, p).first,
              configs: await db.verConfigsColumnas().first,
            ),
        ],
      );
      final d = Directory('/tmp/cneb')..createSync(recursive: true);
      File('${d.path}/r.pdf').writeAsBytesSync(await pdfRegistroCneb(r));
      File('${d.path}/r.xlsx').writeAsBytesSync(excelRegistroCneb(r));
    });
  });
}
