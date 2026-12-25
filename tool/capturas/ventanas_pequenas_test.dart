// Capturas y pruebas de las ventanas pequeñas y de la contraseña.
// Se generan con: flutter test tool/capturas --update-goldens
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:kipu/data/cuenta.dart';
import 'package:kipu/data/database.dart';
import 'package:kipu/data/demo.dart';
import 'package:kipu/main.dart' as app;
import 'package:kipu/screens/evaluacion.dart';
import 'package:kipu/screens/clave.dart';
import 'package:kipu/screens/configuracion.dart' show elegirEstilo;
import 'package:kipu/screens/cursos.dart' show confirmar;
import 'package:kipu/screens/planificacion.dart';
import 'package:kipu/screens/shell.dart';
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

  /// Pantalla con un botón «abrir», para probar una ventana sola.
  Future<void> con(
    WidgetTester t,
    Size tam,
    double dpr,
    void Function(BuildContext) abrir,
  ) async {
    debugDisableShadows = false;
    t.view.physicalSize = tam * dpr;
    t.view.devicePixelRatio = dpr;
    addTearDown(t.view.reset);
    await t.pumpWidget(
      _app(
        Scaffold(
          body: Builder(
            builder: (c) => TextButton(
              onPressed: () => abrir(c),
              child: const Text('abrir'),
            ),
          ),
        ),
      ),
    );
    await esperar(t, 3);
    await t.tap(find.text('abrir'));
    await esperar(t, 10);
  }

  Future<void> base(WidgetTester t, {bool pregunta = true}) =>
      t.runAsync(() async {
        app.db = KipuDb(NativeDatabase.memory());
        await cargarDatosDeEjemplo(app.db);
        await app.db.crearCuentaCorreo(
          correo: 'lucia.ramos@gmail.com',
          clave: 'secreta1',
        );
        await app.db.guardarAjuste('nombre', 'Lucía Ramos Flores');
        if (pregunta) {
          await app.db.guardarPregunta(preguntasClave.first, 'Peluchín');
        }
      });

  void tamano(WidgetTester t, Size tam, double dpr) {
    debugDisableShadows = false;
    t.view.physicalSize = tam * dpr;
    t.view.devicePixelRatio = dpr;
    addTearDown(t.view.reset);
  }

  for (final (donde, tam, dpr) in [('pc', pc, 1.5), ('celular', cel, 2.0)]) {
    testWidgets('$donde: confirmar y color', (t) async {
      await base(t);
      await con(
        t,
        tam,
        dpr,
        (c) => confirmar(
          c,
          '¿Eliminar estudiante?',
          'Se borrarán sus notas y su asistencia. No se puede deshacer.',
        ),
      );
      await foto(t, 'pequena-$donde-eliminar');
      await cerrar(t);
      await con(t, tam, dpr, elegirEstilo);
      await foto(t, 'pequena-$donde-color');
      await cerrar(t);
    });

    testWidgets('$donde: carpeta nueva', (t) async {
      tamano(t, tam, dpr);
      await base(t);
      await t.pumpWidget(_app(const PantallaEvaluacion()));
      await esperar(t);
      await tocar(t, find.text('Nueva carpeta'));
      await foto(t, 'pequena-$donde-carpeta');
      await cerrar(t);
    });

    testWidgets('$donde: vista de planificación', (t) async {
      tamano(t, tam, dpr);
      await base(t);
      await t.pumpWidget(_app(const PantallaPlanificacion()));
      await esperar(t);
      await foto(t, 'pequena-$donde-planificacion');
      await tocar(t, find.text('Semana'));
      await esperar(t);
      await foto(t, 'pequena-$donde-planificacion-semana');
      await cerrar(t);
    });

    testWidgets('$donde: recuperar la contraseña', (t) async {
      await base(t);
      await t.runAsync(() => app.db.cerrarSesion());
      await con(
        t,
        tam,
        dpr,
        (c) => recuperarClave(c, correo: '', hayGoogle: false),
      );
      await t.enterText(find.byType(TextFormField).first, 'Firulais');
      await t.enterText(find.byType(TextFormField).last, 'nueva123');
      await tocar(t, find.text('Guardar'));
      expect(find.text('La respuesta no es correcta.'), findsOneWidget);
      await foto(t, 'pequena-$donde-recuperar');
      await t.enterText(find.byType(TextFormField).first, 'peluchin');
      await tocar(t, find.text('Guardar'));
      expect(find.text('¿Olvidaste tu contraseña?'), findsNothing);
      expect(find.textContaining('ya está guardada'), findsOneWidget);
      await cerrar(t);
    });

    testWidgets('$donde: una cuenta sin pregunta la elige al entrar', (
      t,
    ) async {
      tamano(t, tam, dpr);
      await base(t, pregunta: false);
      await t.pumpWidget(const app.KipuApp());
      await esperar(t);
      expect(find.byType(ProtegerCuenta), findsOneWidget);
      await foto(t, 'pequena-$donde-proteger');
      await tocar(t, find.byType(TextFormField).first);
      await tocar(t, find.text(preguntasClave[2]));
      await t.enterText(find.byType(TextFormField).last, 'Huacho');
      await tocar(t, find.text('Guardar'));
      await esperar(t);
      expect(find.byType(ProtegerCuenta), findsNothing);
      expect(find.byType(Shell), findsOneWidget);
      await cerrar(t);
    });
  }
}
