// Capturas de Completar perfil (no es una prueba normal).
// Se generan con: flutter test tool/capturas/perfil_test.dart --update-goldens
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:kipu/data/database.dart';
import 'package:kipu/main.dart' as app;
import 'package:kipu/screens/bienvenida.dart';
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
    {bool lleno = false}) async {
  await _tam(t, s, dpr);
  await t.runAsync(() async {
    await t.pumpWidget(_app(const CompletarPerfil()));
    for (final img in ['assets/img/profesor.png', 'assets/img/profesora.png']) {
      await precacheImage(AssetImage(img), t.element(find.byType(CompletarPerfil)));
    }
    await Future<void>.delayed(const Duration(milliseconds: 200));
  });
  await t.pumpAndSettle();
  if (lleno) {
    await t.enterText(find.byType(TextFormField).first, 'Lucía Ramos Flores');
    await t.tap(find.text('Profesora').last);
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

  testWidgets('pc', (t) => _foto(t, const Size(1366, 768), 1, 'perfil-pc.png'));
  testWidgets('pc lleno', (t) =>
      _foto(t, const Size(1366, 768), 1, 'perfil-pc-lleno.png', lleno: true));
  testWidgets('celular', (t) => _foto(t, const Size(390, 844), 2, 'perfil-celular.png'));
  testWidgets('celular lleno', (t) =>
      _foto(t, const Size(390, 844), 2, 'perfil-celular-lleno.png', lleno: true));
}
