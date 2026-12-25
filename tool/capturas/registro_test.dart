// Capturas del Registro de notas: barra, menús, búsqueda y vacíos.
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

  const pc = Size(1366, 768);
  const cel = Size(412, 915);

  testWidgets('computadora: barra, más opciones y menú de columna', (t) async {
    await abrirElite(t, pc, 1.5, periodo: 4);
    await foto(t, 'registro-pc');
    await t.tap(find.byTooltip('Más opciones'));
    await esperar(t, 5);
    expect(find.text('Equipos'), findsOneWidget);
    await foto(t, 'registro-pc-mas');
    await t.tapAt(const Offset(5, 5));
    await esperar(t, 5);
    await t.tap(find.text('F1'));
    await esperar(t, 5);
    expect(find.text('Editar columna'), findsOneWidget);
    await foto(t, 'registro-pc-columna');
    await cerrar(t);
  });

  testWidgets('computadora: buscar sin tildes y sin resultados', (t) async {
    await abrirElite(t, pc, 1.5, periodo: 3);
    await t.enterText(find.byType(TextField), 'cordova');
    await esperar(t, 5);
    expect(find.text('Córdova Flores'), findsOneWidget);
    expect(find.text('Castillo Flores'), findsNothing);
    await foto(t, 'registro-pc-buscar');
    await t.enterText(find.byType(TextField), 'zzz');
    await esperar(t, 5);
    await foto(t, 'registro-pc-buscar-vacio');
    await t.tap(find.text('Limpiar búsqueda'));
    await esperar(t, 5);
    expect(find.text('Castillo Flores'), findsOneWidget);
    await cerrar(t);
  });

  testWidgets('computadora mediana y curso sin columnas', (t) async {
    await abrirElite(t, const Size(1000, 700), 1.5, sinColumnas: true);
    expect(find.text('Crea tu primera columna para poner notas'), findsOne);
    await foto(t, 'registro-mediana-sin-columnas');
    await cerrar(t);
  });

  testWidgets('celular: barra, opciones, búsqueda y columna', (t) async {
    await abrirElite(t, cel, 2, periodo: 4);
    await foto(t, 'registro-celular');
    await t.tap(find.byTooltip('Más opciones'));
    await esperar(t, 5);
    await foto(t, 'registro-celular-mas');
    await t.tapAt(const Offset(5, 5));
    await esperar(t, 5);
    await t.tap(find.text('F1'));
    await esperar(t, 5);
    await foto(t, 'registro-celular-columna');
    await t.tapAt(const Offset(5, 5));
    await esperar(t, 5);
    await t.tap(find.byTooltip('Buscar estudiante'));
    await esperar(t, 5);
    await t.enterText(find.byType(TextField), 'cordova');
    await esperar(t, 5);
    await foto(t, 'registro-celular-buscar');
    await t.tap(find.byTooltip('Cerrar búsqueda'));
    await esperar(t, 5);
    expect(find.text('Castillo F.'), findsOneWidget);
    await cerrar(t);
  });

  testWidgets('celular angosto: nada se sale', (t) async {
    await abrirElite(t, const Size(320, 640), 1);
    expect(t.takeException(), isNull);
    await cerrar(t);
  });
}
