// Capturas de la ficha del estudiante: resumen, evidencias y datos.
// Se generan con: flutter test tool/capturas --update-goldens
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:kipu/data/database.dart';
import 'package:kipu/data/demo.dart';
import 'package:kipu/data/registro.dart';
import 'package:kipu/main.dart' as app;
import 'package:kipu/screens/registro.dart';
import 'package:kipu/theme.dart';

Future<void> _fuentes() async {
  final f = FontLoader('Outfit');
  for (final n in ['Regular', 'Medium', 'SemiBold', 'Bold', 'ExtraBold']) {
    f.addFont(rootBundle.load('assets/fonts/Outfit-$n.ttf'));
  }
  await f.load();
}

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
    await _fuentes();
  });

  Future<void> esperar(WidgetTester t, [int veces = 20]) async {
    for (var i = 0; i < veces; i++) {
      await t.runAsync(() => Future.delayed(const Duration(milliseconds: 50)));
      await t.pump(const Duration(milliseconds: 100));
    }
  }

  Future<void> abrirElite(
    WidgetTester t,
    Size tam,
    double dpr, {
    int? periodo,
    bool sinColumnas = false,
  }) async {
    debugDisableShadows = false; // sombras reales en las capturas
    t.view.physicalSize = tam * dpr;
    t.view.devicePixelRatio = dpr;
    addTearDown(t.view.reset);
    late CursoConColegio curso;
    await t.runAsync(() async {
      app.db = KipuDb(NativeDatabase.memory());
      await cargarDatosDeEjemplo(app.db);
      final cursos = await app.db.verCursos().first;
      curso = cursos.firstWhere((c) => c.colegio.nombre == 'Elite School');
      if (periodo != null) {
        await app.db.guardarPeriodoRegistro(curso.curso.id, periodo);
      }
      if (sinColumnas) {
        final p = await app.db.periodoRegistro(curso.curso.id);
        for (final c in await app.db.verColumnas(curso.curso.id, p).first) {
          await app.db.borrarColumna(c.id);
        }
      }
    });
    await t.pumpWidget(_app(RegistroCurso(datos: curso)));
    await esperar(t);
  }

  Future<void> cerrar(WidgetTester t) async {
    debugDisableShadows = true;
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 1));
  }

  Future<void> foto(WidgetTester t, String nombre) async {
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('$nombre.png'),
    );
  }

  Future<void> abrirFichaDe(WidgetTester t, Size tam, double dpr, String a) async {
    await abrirElite(t, tam, dpr, periodo: 4);
    await t.tap(find.text(a));
    await esperar(t);
  }

  testWidgets('computadora: ficha y salir sin guardar', (t) async {
    await abrirFichaDe(t, const Size(1366, 900), 1.5, 'Castillo Quispe');
    // El mismo promedio que la columna fija del registro.
    expect(find.text('10,8'), findsWidgets);
    expect(find.textContaining('app de estudio'), findsNothing);
    await foto(t, 'ficha-pc');
    // Sin cambios se cierra de una vez.
    await t.tap(find.text('Cancelar'));
    await esperar(t, 5);
    expect(find.text('Cancelar'), findsNothing);
    // Con cambios pregunta, también al tocar fuera.
    await t.tap(find.text('Castillo Quispe'));
    await esperar(t);
    await t.enterText(find.byType(TextField).at(1), 'Otro nombre');
    await t.pump();
    await t.tapAt(const Offset(5, 5));
    await esperar(t, 5);
    expect(find.text('¿Salir sin guardar?'), findsOneWidget);
    await t.tap(find.text('Salir sin guardar'));
    await esperar(t, 5);
    expect(find.text('Guardar'), findsNothing);
    await cerrar(t);
  });

  testWidgets('celular: resumen y datos', (t) async {
    await abrirFichaDe(t, const Size(412, 915), 2, 'Castillo Q.');
    await foto(t, 'ficha-celular');
    await t.tap(find.text('Datos'));
    await esperar(t, 5);
    await foto(t, 'ficha-celular-datos');
    await cerrar(t);
  });

  testWidgets('computadora: estudiante nuevo e importar', (t) async {
    await abrirElite(t, const Size(1366, 900), 1.5, periodo: 4);
    await t.tap(find.byTooltip('Más opciones'));
    await esperar(t, 5);
    await t.tap(find.text('Nuevo estudiante'));
    await esperar(t, 5);
    await foto(t, 'ficha-pc-nuevo');
    await t.tap(find.text('Cancelar'));
    await esperar(t, 5);
    await t.tap(find.byTooltip('Más opciones'));
    await esperar(t, 5);
    await t.tap(find.text('Importar estudiantes'));
    await esperar(t, 5);
    await foto(t, 'ficha-pc-importar');
    await cerrar(t);
  });

  testWidgets('celular angosto: nada se sale', (t) async {
    await abrirFichaDe(t, const Size(340, 680), 1, 'Castillo Q.');
    expect(t.takeException(), isNull);
    await cerrar(t);
  });
}
