// Capturas de Inicio (no es una prueba normal).
// Se generan con: flutter test tool/capturas/inicio_test.dart --update-goldens
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:kipu/data/database.dart';
import 'package:kipu/main.dart' as app;
import 'package:kipu/data/cuenta.dart';
import 'package:kipu/data/demo.dart';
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

Future<void> _foto(WidgetTester t, Size s, double dpr, String nombre,
    {bool demo = false, bool plegado = false}) async {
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
    await Future<void>.delayed(const Duration(milliseconds: 600));
  });
  await t.pump(const Duration(seconds: 2));
  await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 300)));
  await t.pump(const Duration(seconds: 2));
  await expectLater(find.byType(MaterialApp), matchesGoldenFile(nombre));
  await t.pumpWidget(const SizedBox());
  await t.pump(const Duration(seconds: 1));
}

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  setUpAll(() async {
    await initializeDateFormatting('es_PE');
    await _fuentes();
  });

  testWidgets('pc vacio', (t) => _foto(t, const Size(1366, 768), 1, 'inicio-pc-vacio.png'));
  testWidgets('pc', (t) => _foto(t, const Size(1366, 768), 1, 'inicio-pc.png', demo: true));
  testWidgets('pc plegado', (t) =>
      _foto(t, const Size(1366, 768), 1, 'inicio-pc-plegado.png', demo: true, plegado: true));
  testWidgets('celular vacio', (t) => _foto(t, const Size(390, 844), 2, 'inicio-celular-vacio.png'));
  testWidgets('celular', (t) => _foto(t, const Size(390, 844), 2, 'inicio-celular.png', demo: true));
}
