// Capturas y pruebas de importar estudiantes, tamaño de letra y PIN.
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
import 'package:kipu/data/preferencias.dart';
import 'package:kipu/data/registro.dart';
import 'package:kipu/main.dart' as app;
import 'package:kipu/screens/mas_ajustes.dart';
import 'package:kipu/screens/pin.dart';
import 'package:kipu/screens/registro.dart';
import 'package:kipu/theme.dart';

Future<void> _fuentes() async {
  final f = FontLoader('Outfit');
  for (final n in ['Regular', 'Medium', 'SemiBold', 'Bold', 'ExtraBold']) {
    f.addFont(rootBundle.load('assets/fonts/Outfit-$n.ttf'));
  }
  await f.load();
  await (FontLoader(
    'MaterialIcons',
  )..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'))).load();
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

  late CursoConColegio curso;

  Future<void> abrirElite(
    WidgetTester t,
    Size tam,
    double dpr, {
    int? periodo,
  }) async {
    debugDisableShadows = false; // sombras reales en las capturas
    t.view.physicalSize = tam * dpr;
    t.view.devicePixelRatio = dpr;
    addTearDown(t.view.reset);
    await t.runAsync(() async {
      app.db = KipuDb(NativeDatabase.memory());
      await cargarDatosDeEjemplo(app.db);
      final cursos = await app.db.verCursos().first;
      curso = cursos.firstWhere((c) => c.colegio.nombre == 'Elite School');
      if (periodo != null) {
        await app.db.guardarPeriodoRegistro(curso.curso.id, periodo);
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

  Future<void> tocar(WidgetTester t, Finder f) async {
    await t.ensureVisible(f);
    await t.pump();
    await t.tap(f);
    await esperar(t, 5);
  }

  Future<void> escribir(WidgetTester t, String pin) async {
    for (final c in pin.split('')) {
      await t.sendKeyEvent(
        LogicalKeyboardKey(LogicalKeyboardKey.digit0.keyId + int.parse(c)),
        character: c,
      );
      await esperar(t, 2);
    }
    await esperar(t, 5);
  }

  for (final (donde, tam, dpr) in [('pc', pc, 1.5), ('celular', cel, 2.0)]) {
    testWidgets('$donde: importar estudiantes', (t) async {
      await abrirElite(t, tam, dpr, periodo: 4);
      await tocar(t, find.byTooltip('Más opciones'));
      await tocar(t, find.text('Importar estudiantes'));
      await foto(t, 'importar-$donde');
      await tocar(t, find.text('Pegar lista'));
      await t.enterText(
        find.byType(TextField).last,
        '1. ZAVALA RÍOS, José\n'
        '2. ZÚÑIGA PAZ, Ana María\n'
        '3. Castillo Flores, Leonardo\n'
        '4. YUPANQUI SOTO',
      );
      await esperar(t, 5);
      expect(find.text('3 estudiantes nuevos'), findsOneWidget);
      expect(find.text('Ya está'), findsOneWidget);
      expect(find.text('Sin nombres'), findsOneWidget);
      await foto(t, 'importar-$donde-pegar');
      await tocar(t, find.text('Agregar 3'));
      expect(find.textContaining('Se agregaron 3'), findsOneWidget);
      await cerrar(t);
    });

    testWidgets('$donde: tamaño de letra y PIN', (t) async {
      await abrirElite(t, tam, dpr);
      await t.pumpWidget(_app(const MasAjustes()));
      await esperar(t, 5);
      await foto(t, 'ajustes-$donde');
      await tocar(t, find.text('Muy grande'));
      expect(escalaLetra.value, 1.3);
      await tocar(t, find.text('Normal'));

      // Con el teclado de la computadora; si no coinciden, avisa.
      await tocar(t, find.text('Poner PIN'));
      await escribir(t, '1234');
      expect(find.text('Repite tu PIN'), findsOneWidget);
      await escribir(t, '9999');
      expect(find.text('No coinciden. Empieza de nuevo'), findsOneWidget);
      await foto(t, 'ajustes-$donde-pin');
      await escribir(t, '1234');
      await escribir(t, '1234');
      expect(find.text('Quitar PIN'), findsOneWidget);
      await foto(t, 'ajustes-$donde-con-pin');

      await tocar(t, find.text('Quitar PIN'));
      await escribir(t, '1111');
      expect(find.text('PIN incorrecto'), findsOneWidget);
      await escribir(t, '1234');
      expect(find.text('Poner PIN'), findsOneWidget);
      await cerrar(t);
    });
  }

  Future<void> bloquear(WidgetTester t, Size tam, double dpr) async {
    debugDisableShadows = false;
    t.view.physicalSize = tam * dpr;
    t.view.devicePixelRatio = dpr;
    addTearDown(t.view.reset);
    await t.runAsync(() async {
      app.db = KipuDb(NativeDatabase.memory());
      await app.db.guardarPin('4321');
      await app.db.guardarAjuste('nombre', 'Yaritza');
      await app.db.guardarAjuste('genero', 'profesora');
    });
    appBloqueada.value = true;
    // Igual que en la app: el bloqueo va encima del Navigator.
    await t.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: kipuTema(),
        builder: (_, hijo) => Stack(
          children: [
            hijo!,
            const Positioned.fill(child: PantallaBloqueo()),
          ],
        ),
        home: const Scaffold(body: TextField(autofocus: true)),
      ),
    );
    await esperar(t, 10);
  }

  for (final (donde, tam, dpr) in [('pc', pc, 1.5), ('celular', cel, 2.0)]) {
    testWidgets('$donde: pantalla de bloqueo', (t) async {
      await bloquear(t, tam, dpr);
      await foto(t, 'bloqueo-$donde');
      await escribir(t, '1111');
      expect(find.text('PIN incorrecto'), findsOneWidget);
      await foto(t, 'bloqueo-$donde-error');
      await tocar(t, find.text('¿Olvidaste tu PIN?'));
      await foto(t, 'bloqueo-$donde-olvido');
      await tocar(t, find.text('Volver'));
      await escribir(t, '4321');
      expect(t.takeException(), isNull);
      expect(appBloqueada.value, isFalse);
      await cerrar(t);
    });
  }

  testWidgets('bloqueo en un celular chico', (t) async {
    await bloquear(t, const Size(320, 568), 1);
    expect(t.takeException(), isNull);
    appBloqueada.value = false;
    await cerrar(t);
  });
}
