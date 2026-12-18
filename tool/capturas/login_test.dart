// Capturas del login (no es una prueba normal).
// Se generan con: flutter test tool/capturas/login_test.dart --update-goldens
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:kipu/data/database.dart';
import 'package:kipu/main.dart' as app;
import 'package:kipu/screens/entrada.dart';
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
    {bool iniciar = false}) async {
  await _tam(t, s, dpr);
  await t.runAsync(() async {
    await t.pumpWidget(_app(const Entrada()));
    for (final img in ['assets/img/profesor.png', 'assets/img/profesora.png']) {
      await precacheImage(AssetImage(img), t.element(find.byType(Entrada)));
    }
  });
  await t.pumpAndSettle();
  if (iniciar) {
    await t.tap(find.text('Iniciar sesión').first);
    await t.pumpAndSettle();
  }
  await expectLater(find.byType(MaterialApp), matchesGoldenFile(nombre));
}

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  setUpAll(() async {
    await initializeDateFormatting('es_PE');
    await _fuentes();
    app.db = KipuDb(NativeDatabase.memory());
  });

  testWidgets('pc', (t) => _foto(t, const Size(1366, 768), 1, 'login-pc.png'));
  testWidgets('pc iniciar', (t) =>
      _foto(t, const Size(1366, 768), 1, 'login-pc-iniciar.png', iniciar: true));
  testWidgets('celular', (t) => _foto(t, const Size(390, 844), 2, 'login-celular.png'));
}
