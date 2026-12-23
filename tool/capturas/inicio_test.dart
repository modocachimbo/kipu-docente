// Capturas de Inicio (no es una prueba normal).
// Se generan con: flutter test tool/capturas/inicio_test.dart --update-goldens
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show debugDisableShadows;
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:kipu/data/database.dart';
import 'package:kipu/main.dart' as app;
import 'package:kipu/data/cuenta.dart';
import 'package:kipu/data/demo.dart';
import 'package:kipu/screens/inicio.dart'
    show BotonCampana, FotoPerfil, relojClases;
import 'package:kipu/screens/asistencia.dart' show PasarLista;
import 'package:kipu/screens/registro.dart' show RegistroCurso;
import 'package:kipu/screens/shell.dart';
import 'package:kipu/theme.dart';

Future<void> _fuentes() async {
  final f = FontLoader('Outfit');
  for (final n in ['Regular', 'Medium', 'SemiBold', 'Bold', 'ExtraBold']) {
    f.addFont(rootBundle.load('assets/fonts/Outfit-$n.ttf'));
  }
  await f.load();
  final m = FontLoader('MaterialIcons');
  m.addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'));
  await m.load();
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

Future<void> _tam(WidgetTester t, Size s, double dpr) async {
  t.view.physicalSize = s * dpr;
  t.view.devicePixelRatio = dpr;
  addTearDown(t.view.reset);
}

Future<void> _foto(
  WidgetTester t,
  Size s,
  double dpr,
  String nombre, {
  bool demo = false,
  bool plegado = false,
  String? buscar,
  bool pdf = false,
}) async {
  await _tam(t, s, dpr);
  await t.runAsync(() async {
    app.db = KipuDb(NativeDatabase.memory());
    if (demo) await cargarDatosDeEjemplo(app.db);
    await app.db.guardarPerfil(
      nombre: 'Lucía Ramos Flores',
      genero: 'profesora',
      lugar: 'Huacho',
      cumple: null,
      celular: '',
    );
    if (plegado) await app.db.guardarAjuste('menu_plegado', '1');
    await t.pumpWidget(_app(const Shell()));
    for (final img in ['assets/img/profesor.png', 'assets/img/profesora.png']) {
      await precacheImage(AssetImage(img), t.element(find.byType(Shell)));
    }
    await Future<void>.delayed(const Duration(milliseconds: 1800));
  });
  await t.pump(const Duration(seconds: 2));
  await t.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 300)),
  );
  await t.pump(const Duration(seconds: 2));
  if (buscar != null) {
    // En pruebas las sombras se pintan como bordes negros; aquí las reales.
    debugDisableShadows = false;
    addTearDown(() => debugDisableShadows = true);
    await t.tap(find.text('Buscar estudiante'));
    await t.pump(const Duration(seconds: 1));
    if (buscar.isNotEmpty) {
      await t.enterText(find.byType(TextField).last, buscar);
      for (var i = 0; i < 4; i++) {
        await t.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 200)),
        );
        await t.pump(const Duration(milliseconds: 300));
      }
    }
    await t.pump(const Duration(seconds: 1));
  }
  if (pdf) {
    debugDisableShadows = false;
    addTearDown(() => debugDisableShadows = true);
    await t.runAsync(() => Future<void>.delayed(const Duration(seconds: 2)));
    await t.pump(const Duration(seconds: 1));
    if (nombre.contains('ventana')) {
      await t.tap(find.text('PDF'));
      await t.pump();
      await t.pump(const Duration(seconds: 1));
    }
  }
  await expectLater(find.byType(MaterialApp), matchesGoldenFile(nombre));
  await t.pumpWidget(const SizedBox());
  await t.pump(const Duration(seconds: 1));
}

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  setUpAll(() async {
    // Viernes a media mañana: una clase terminada, una en curso y una por venir.
    relojClases = () => DateTime(2026, 12, 18, 10, 20);
    await initializeDateFormatting('es_PE');
    await _fuentes();
  });

  testWidgets(
    'pc vacio',
    (t) => _foto(t, const Size(1366, 768), 1, 'inicio-pc-vacio.png'),
  );
  testWidgets(
    'pc',
    (t) => _foto(t, const Size(1366, 768), 1, 'inicio-pc.png', demo: true),
  );
  testWidgets(
    'pc plegado',
    (t) => _foto(
      t,
      const Size(1366, 768),
      1,
      'inicio-pc-plegado.png',
      demo: true,
      plegado: true,
    ),
  );
  testWidgets(
    'pc buscar vacio',
    (t) => _foto(
      t,
      const Size(1366, 768),
      1,
      'inicio-buscar-vacio.png',
      demo: true,
      buscar: '',
    ),
  );
  testWidgets(
    'pc buscar',
    (t) => _foto(
      t,
      const Size(1366, 768),
      1,
      'inicio-buscar.png',
      demo: true,
      buscar: 'ra',
    ),
  );
  testWidgets(
    'celular buscar',
    (t) => _foto(
      t,
      const Size(390, 844),
      2,
      'inicio-buscar-celular.png',
      demo: true,
      buscar: 'ra',
    ),
  );
  testWidgets('campana y perfil', (t) async {
    await _tam(t, const Size(360, 110), 2);
    await t.runAsync(() async {
      await t.pumpWidget(
        _app(
          Scaffold(
            backgroundColor: KipuColores.fondo,
            body: Center(
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  BotonCampana(cuantos: 5, onTap: () {}),
                  const SizedBox(width: 12),
                  FotoPerfil(profesora: true, verificado: false, onTap: () {}),
                  const SizedBox(width: 40),
                  BotonCampana(cuantos: 0, onTap: () {}),
                  const SizedBox(width: 12),
                  FotoPerfil(profesora: true, verificado: true, onTap: () {}),
                ],
              ),
            ),
          ),
        ),
      );
      await precacheImage(
        const AssetImage('assets/img/profesora.png'),
        t.element(find.byType(Scaffold)),
      );
    });
    await t.pump(const Duration(seconds: 2));
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('campana-perfil.png'),
    );
  });
  testWidgets(
    'celular vacio',
    (t) => _foto(t, const Size(390, 844), 2, 'inicio-celular-vacio.png'),
  );
  testWidgets(
    'celular',
    (t) => _foto(t, const Size(390, 844), 2, 'inicio-celular.png', demo: true),
  );
  testWidgets(
    'apoyo',
    (t) => _foto(
      t,
      const Size(1366, 1500),
      1,
      'inicio-apoyo.png',
      demo: true,
      pdf: true,
    ),
  );
  testWidgets(
    'apoyo ventana',
    (t) => _foto(
      t,
      const Size(1366, 1500),
      1,
      'inicio-apoyo-ventana.png',
      demo: true,
      pdf: true,
    ),
  );
  testWidgets('plegando', (t) async {
    await _tam(t, const Size(1366, 768), 1);
    await t.runAsync(() async {
      app.db = KipuDb(NativeDatabase.memory());
      await cargarDatosDeEjemplo(app.db);
      await app.db.guardarPerfil(
        nombre: 'Javier Ramos',
        genero: 'profesor',
        lugar: 'Huacho',
        cumple: null,
        celular: '',
      );
      await t.pumpWidget(_app(const Shell()));
      for (final img in ['assets/img/profesor.png', 'assets/img/profesora.png']) {
        await precacheImage(AssetImage(img), t.element(find.byType(Shell)));
      }
      await Future<void>.delayed(const Duration(milliseconds: 600));
    });
    for (var i = 0; i < 6; i++) {
      await t.pump(const Duration(milliseconds: 500));
      await t.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 300)),
      );
    }
    await t.pump(const Duration(seconds: 2));
    final g = await t.startGesture(t.getCenter(find.byTooltip('Plegar menú')));
    await t.pump(const Duration(milliseconds: 60));
    await g.up();
    for (var i = 0; i < 5; i++) {
      await t.pump(const Duration(milliseconds: 50));
      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('plegando-$i.png'),
      );
    }
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 1));
  });

  testWidgets('los botones de Inicio abren lo suyo', (t) async {
    await _tam(t, const Size(1366, 768), 1);
    await t.runAsync(() async {
      app.db = KipuDb(NativeDatabase.memory());
      await cargarDatosDeEjemplo(app.db);
      await t.pumpWidget(_app(const Shell()));
    });
    Future<void> esperar() async {
      for (var i = 0; i < 12; i++) {
        await t.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 50)),
        );
        await t.pump(const Duration(milliseconds: 150));
      }
    }

    await esperar();
    // La clase abre su registro.
    await t.tap(find.text('11:40'));
    await esperar();
    expect(find.byType(RegistroCurso), findsOneWidget);
    Navigator.of(t.element(find.byType(RegistroCurso))).pop();
    await esperar();
    // El visto abre la asistencia de esa clase.
    await t.tap(find.byTooltip('Asistencia tomada · tócala para corregirla').first);
    await esperar();
    expect(find.byType(PasarLista), findsOneWidget);
    Navigator.of(t.element(find.byType(PasarLista))).pop();
    await esperar();
    // Agregar evento abre el formulario.
    await t.tap(find.text('Agregar evento'));
    await esperar();
    expect(find.byType(Dialog), findsOneWidget);
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 1));
  });

  testWidgets('los niveles salen de las notas del registro', (t) async {
    await _tam(t, const Size(1366, 1000), 1);
    await t.runAsync(() async {
      app.db = KipuDb(NativeDatabase.memory());
      await cargarDatosDeEjemplo(app.db);
      // La tabla antigua solo la llenan los datos de ejemplo.
      await app.db.delete(app.db.notas).go();
      await t.pumpWidget(_app(const Shell()));
      await Future<void>.delayed(const Duration(seconds: 2));
    });
    await t.pump(const Duration(seconds: 2));
    expect(find.text('Poner notas'), findsNothing);
    expect(find.text('Destacado'), findsOneWidget);
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 1));
  });

  testWidgets('con cursos y sin notas no ofrece datos de ejemplo', (t) async {
    await _tam(t, const Size(1366, 1000), 1);
    await t.runAsync(() async {
      app.db = KipuDb(NativeDatabase.memory());
      await cargarDatosDeEjemplo(app.db);
      await app.db.delete(app.db.registroNotas).go();
      await app.db.delete(app.db.registroColumnas).go();
      await app.db.delete(app.db.asistencias).go();
      await t.pumpWidget(_app(const Shell()));
      await Future<void>.delayed(const Duration(seconds: 1));
    });
    await t.pump(const Duration(seconds: 2));
    expect(find.text('Poner notas'), findsOneWidget);
    expect(find.text('Pasar lista'), findsOneWidget);
    expect(find.textContaining('jemplo'), findsNothing);
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('inicio-pc-sin-notas.png'),
    );
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 1));
  });
}
