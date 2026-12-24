// Capturas y pruebas de las ventanas del Registro: poner nota, columna,
// equipos y colores.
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

  Future<void> menu(WidgetTester t, String opcion) async {
    await tocar(t, find.byTooltip('Más opciones'));
    await tocar(t, find.text(opcion));
  }

  /// La nota guardada en la columna para un estudiante.
  Future<String?> nota(WidgetTester t, String codigo, String apellido) async {
    String? v;
    await t.runAsync(() async {
      final id = curso.curso.id;
      final e = (await app.db.verEstudiantes(id).first).firstWhere(
        (e) => e.apellidos.toUpperCase().startsWith(apellido.toUpperCase()),
      );
      final c = (await app.db.verColumnas(id, 4).first).firstWhere(
        (c) => c.codigo == codigo,
      );
      v = (await app.db.verNotasRegistro(id, 4).first)[c.id]?[e.id];
    });
    return v;
  }

  for (final (donde, tam, dpr) in [('pc', pc, 1.5), ('celular', cel, 2.0)]) {
    testWidgets('$donde: poner nota', (t) async {
      await abrirElite(t, tam, dpr, periodo: 4);
      await tocar(t, find.text('15').first);
      await foto(t, 'ventana-$donde-nota');

      // La primera tecla reemplaza el 15 que había.
      await t.sendKeyEvent(LogicalKeyboardKey.digit1, character: '1');
      await t.sendKeyEvent(LogicalKeyboardKey.digit8, character: '8');
      await esperar(t, 3);
      await tocar(t, find.byTooltip('Cerrar'));
      expect(find.text('¿Guardar la nota 18?'), findsOneWidget);
      await foto(t, 'ventana-$donde-nota-cerrar');
      await tocar(t, find.text('Guardar'));
      expect(await nota(t, 'F1', 'Castillo Flores'), startsWith('18'));
      expect(find.text('Guardar y seguir'), findsNothing);

      // Borrar y seguir la quita.
      await tocar(t, find.text('18').first);
      await t.sendKeyEvent(LogicalKeyboardKey.backspace);
      await t.sendKeyEvent(LogicalKeyboardKey.backspace);
      await tocar(t, find.text('Guardar y seguir'));
      expect(await nota(t, 'F1', 'Castillo Flores'), isNull);
      await cerrar(t);
    });

    testWidgets('$donde: columna', (t) async {
      await abrirElite(t, tam, dpr, periodo: 4);
      await tocar(
        t,
        donde == 'pc'
            ? find.text('Nueva columna')
            : find.byType(FloatingActionButton),
      );
      if (find.text('Tema (opcional)').evaluate().isEmpty) {
        await tocar(t, find.text('Nueva columna').last);
      }
      await foto(t, 'ventana-$donde-columna');
      await t.enterText(find.widgetWithText(TextField, 'Código'), 'f1');
      await esperar(t, 3);
      await tocar(t, find.text('Crear columna'));
      expect(find.textContaining('Ya hay una columna'), findsOneWidget);
      await foto(t, 'ventana-$donde-columna-repetida');
      await tocar(t, find.byTooltip('Cerrar'));
      expect(find.text('¿Salir sin guardar?'), findsOneWidget);
      await tocar(t, find.text('Salir'));
      expect(find.text('Tema (opcional)'), findsNothing);

      // Editar sin cambios se cierra sin preguntar.
      await tocar(t, find.text('F1'));
      await tocar(t, find.text('Editar columna'));
      await foto(t, 'ventana-$donde-columna-editar');
      await tocar(t, find.byTooltip('Cerrar'));
      expect(find.text('Tema (opcional)'), findsNothing);
      await cerrar(t);
    });

    testWidgets('$donde: equipos', (t) async {
      await abrirElite(t, tam, dpr, periodo: 4);
      await menu(t, 'Equipos');
      await foto(t, 'ventana-$donde-equipos');
      await tocar(t, find.text('Armar nuevos equipos'));
      await tocar(t, find.text('Guardar'));
      expect(find.textContaining('Pon a tus estudiantes'), findsOneWidget);
      await tocar(t, find.byTooltip('Más'));
      await tocar(t, find.text('Al azar'));
      await foto(t, 'ventana-$donde-equipos-editar');
      await tocar(t, find.text('Guardar'));
      await foto(t, 'ventana-$donde-equipos-ver');
      await cerrar(t);
    });

    testWidgets('$donde: colores', (t) async {
      await abrirElite(t, tam, dpr, periodo: 4);
      await menu(t, 'Colores del registro');
      await foto(t, 'ventana-$donde-colores');
      await tocar(t, find.byTooltip('Cerrar'));
      expect(find.text('¿Salir sin guardar?'), findsNothing);
      await cerrar(t);
    });
  }
}
