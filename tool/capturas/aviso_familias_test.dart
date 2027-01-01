// Capturas del aviso a todas las familias de un curso.
// Se generan con: flutter test tool/capturas --update-goldens
import 'package:drift/drift.dart' show Value, driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:kipu/data/aviso_familias.dart';
import 'package:kipu/data/database.dart';
import 'package:kipu/data/demo.dart';
import 'package:kipu/main.dart' as app;
import 'package:kipu/screens/diario.dart';
import 'package:kipu/screens/diario_estudiantes.dart';
import 'package:kipu/screens/registro.dart';
import 'package:kipu/theme.dart';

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
    final f = FontLoader('Outfit');
    for (final n in ['Regular', 'Medium', 'SemiBold', 'Bold', 'ExtraBold']) {
      f.addFont(rootBundle.load('assets/fonts/Outfit-$n.ttf'));
    }
    await f.load();
  });

  Future<void> esperar(WidgetTester t, [int veces = 6]) async {
    for (var i = 0; i < veces; i++) {
      await t.runAsync(() => Future.delayed(const Duration(milliseconds: 40)));
      await t.pump(const Duration(milliseconds: 100));
    }
  }

  Future<CursoConColegio> preparar(WidgetTester t, Size tam, double dpr) async {
    debugDisableShadows = false;
    t.view.physicalSize = tam * dpr;
    t.view.devicePixelRatio = dpr;
    addTearDown(t.view.reset);
    late CursoConColegio c;
    await t.runAsync(() async {
      app.db = KipuDb(NativeDatabase.memory());
      await cargarDatosDeEjemplo(app.db);
      c = (await app.db.verCursos().first).firstWhere(
        (c) => c.colegio.nombre == 'I.E. Nikola Tesla',
      );
      // Dos familias sin celular.
      final l = await app.db.verEstudiantes(c.curso.id).first;
      for (final e in [l[3], l[7]]) {
        await app.db
            .update(app.db.estudiantes)
            .replace(e.copyWith(telefono: const Value(null)));
      }
    });
    return c;
  }

  Future<void> foto(WidgetTester t, String nombre) async {
    expect(t.takeException(), isNull);
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('aviso-$nombre.png'),
    );
    debugDisableShadows = false;
  }

  Future<void> tocar(WidgetTester t, Finder f) async {
    await t.ensureVisible(f);
    await esperar(t, 2);
    await t.tap(f);
    await esperar(t);
  }

  Future<void> cerrar(WidgetTester t) async {
    debugDisableShadows = true;
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 1));
  }

  for (final (n, tam, dpr) in [
    ('pc', const Size(1440, 900), 1.5),
    ('celular', const Size(390, 844), 2.0),
    ('angosto', const Size(320, 640), 1.0),
  ]) {
    testWidgets('aviso $n', (t) async {
      final c = await preparar(t, tam, dpr);
      final chats = <(String, String)>[];
      var abre = true;
      abrirChat = (cel, texto) async {
        if (abre) chats.add((cel, texto));
        return abre;
      };
      await t.pumpWidget(_app(const Scaffold(body: PantallaDiario())));
      await esperar(t, 16);
      await tocar(t, find.text('Reuniones'));
      await foto(t, 'entrada-$n');
      await t.pumpWidget(
        _app(
          Scaffold(
            body: Builder(
              builder: (x) => TextButton(
                onPressed: () => avisarFamilias(x, cursoId: c.curso.id),
                child: const Text('abrir'),
              ),
            ),
          ),
        ),
      );
      await tocar(t, find.text('abrir'));
      await tocar(t, find.text('Reunión'));
      // Con datos vacíos no deja enviar.
      await tocar(t, find.text('Elegir a quién enviar'));
      expect(find.text('Completa o borra: Día, Hora, Lugar'), findsOneWidget);
      final campo = t
          .widget<TextField>(find.byKey(const Key('aviso')))
          .controller!;
      await t.enterText(
        find.byKey(const Key('aviso')),
        campo.text
            .replaceFirst('Día: ', 'Día: viernes 8 de enero')
            .replaceFirst('Hora: ', 'Hora: 4:00 p. m.')
            .replaceFirst('Lugar: ', 'Lugar: aula 3.° B'),
      );
      await esperar(t, 3);
      await foto(t, 'mensaje-$n');
      await tocar(t, find.text('Elegir a quién enviar'));
      expect(find.text('Sin celular · 2'), findsOneWidget);
      // Si WhatsApp no abre, no se marca.
      abre = false;
      await tocar(t, find.text('Abrir WhatsApp'));
      expect(find.textContaining('No se pudo abrir'), findsOneWidget);
      expect(find.textContaining('Enviar · 0 de'), findsOneWidget);
      abre = true;
      await tocar(t, find.text('Abrir WhatsApp'));
      await tocar(t, find.text('Abrir WhatsApp'));
      await tocar(t, find.text('Dejar para después'));
      await tocar(t, find.text('Abrir WhatsApp'));
      expect(chats.map((x) => x.$1).toSet().length, 3);
      for (final (_, m) in chats) {
        expect(m, isNot(contains('{')));
        expect(m, contains('viernes 8 de enero'));
      }
      expect(find.textContaining('Enviar · 3 de'), findsOneWidget);
      await t.ensureVisible(find.byTooltip('Cerrar'));
      await esperar(t, 2);
      await foto(t, 'enviar-$n');
      await tocar(t, find.byTooltip('Quitar la marca de enviado').first);
      await tocar(t, find.byTooltip('Cerrar'));
      // Al volver, sigue donde se quedó.
      await tocar(t, find.text('abrir'));
      expect(find.textContaining('Enviar · 2 de'), findsOneWidget);
      expect(find.text('Abrir WhatsApp'), findsOneWidget);
      // Se termina con todas.
      while (find.text('Abrir WhatsApp').evaluate().isNotEmpty) {
        await t.ensureVisible(find.text('Abrir WhatsApp'));
        await esperar(t, 1);
        await t.tap(find.text('Abrir WhatsApp'));
        await esperar(t, 2);
      }
      await foto(t, 'listo-$n');
      await tocar(t, find.text('Empezar otro aviso'));
      await tocar(t, find.text('Empezar'));
      final a = await t.runAsync(() => app.db.leerAvisoFamilias(c.curso.id));
      expect(a!.texto, '');
      expect(a.enviados, isEmpty);
      await cerrar(t);
    });
  }

  testWidgets('desde el registro', (t) async {
    final c = await preparar(t, const Size(390, 844), 1);
    await t.pumpWidget(_app(RegistroCurso(datos: c)));
    await esperar(t, 20);
    await t.tap(find.byType(FloatingActionButton));
    await esperar(t);
    await tocar(t, find.text('Avisar a las familias'));
    expect(find.text('Empieza con un modelo'), findsOneWidget);
    await foto(t, 'registro');
    await cerrar(t);
  });
}
