// Capturas del login (no es una prueba normal).
// Se generan con: flutter test tool/capturas/login_test.dart --update-goldens
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:kipu/data/cuenta.dart';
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

Future<void> _foto(
  WidgetTester t,
  Size s,
  double dpr,
  String nombre, {
  bool iniciar = false,
}) async {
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

  for (final (donde, tam) in [
    ('pc', const Size(1366, 768)),
    ('celular', const Size(390, 844)),
  ]) {
    testWidgets(donde, (t) => _foto(t, tam, 2, 'login-$donde.png'));

    testWidgets('$donde: iniciar sesión, error y contraseña olvidada', (
      t,
    ) async {
      await _foto(t, tam, 2, 'login-$donde-iniciar.png', iniciar: true);
      await t.enterText(find.byType(TextFormField).first, 'ana@correo.com');
      await t.enterText(find.byType(TextFormField).last, '123456');
      await t.ensureVisible(find.text('Iniciar sesión').last);
      await t.tap(find.text('Iniciar sesión').last);
      await t.pumpAndSettle();
      expect(find.textContaining('No hay ninguna cuenta'), findsOneWidget);
      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('login-$donde-error.png'),
      );
      await t.ensureVisible(find.text('¿Olvidaste tu contraseña?'));
      await t.tap(find.text('¿Olvidaste tu contraseña?'));
      await t.pumpAndSettle();
      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('login-$donde-olvido.png'),
      );
      await t.tap(find.text('Poner contraseña nueva'));
      await t.pumpAndSettle();
      expect(find.text('Contraseña (mínimo 6)'), findsOneWidget);
      expect(find.text('ana@correo.com'), findsOneWidget);
    });
  }

  testWidgets('pantallas chicas sin desbordes', (t) async {
    for (final tam in const [Size(320, 568), Size(900, 600), Size(800, 1280)]) {
      await _tam(t, tam, 1);
      await t.pumpWidget(_app(const Entrada()));
      await t.pumpAndSettle();
      expect(t.takeException(), isNull, reason: '$tam');
    }
  });

  testWidgets('si ya hay cuenta, empieza en iniciar sesión', (t) async {
    await t.runAsync(
      () => app.db.crearCuentaCorreo(correo: 'ana@correo.com', clave: '123456'),
    );
    await _tam(t, const Size(390, 844), 1);
    await t.runAsync(() async {
      await t.pumpWidget(_app(const Entrada()));
      await Future<void>.delayed(const Duration(milliseconds: 100));
    });
    await t.pumpAndSettle();
    expect(find.text('ana@correo.com'), findsOneWidget);
    expect(find.text('¿Olvidaste tu contraseña?'), findsOneWidget);
  });
}
