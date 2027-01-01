// Capturas del aviso a quienes faltaron o no presentaron un trabajo.
// Se generan con: flutter test tool/capturas --update-goldens
import 'package:drift/drift.dart' show Value, driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:kipu/data/academico.dart';
import 'package:kipu/data/database.dart';
import 'package:kipu/data/demo.dart';
import 'package:kipu/data/registro.dart';
import 'package:kipu/main.dart' as app;
import 'package:kipu/screens/asistencia.dart';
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
      matchesGoldenFile('rapido-$nombre.png'),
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
    testWidgets('faltas $n', (t) async {
      final c = await preparar(t, tam, dpr);
      final chats = <String>[];
      abrirChat = (cel, texto) async {
        chats.add(texto);
        return true;
      };
      // Hoy: dos faltas (una sin celular), una tardanza y una justificada.
      await t.runAsync(() async {
        final l = await app.db.verEstudiantes(c.curso.id).first;
        final hoy = claveFecha(DateTime.now());
        for (final (i, e) in l.indexed) {
          await app.db.marcarAsistencia(e.id, hoy, switch (i) {
            1 || 3 => 'F',
            5 => 'T',
            6 => 'J',
            _ => 'P',
          });
        }
      });
      await t.pumpWidget(_app(Scaffold(body: PasarLista(datos: c))));
      await esperar(t, 16);
      await foto(t, 'asistencia-$n');
      await tocar(t, find.text('Avisar (3)'));
      expect(find.text('Sin celular · 1'), findsOneWidget);
      await foto(t, 'faltas-$n');
      // Los mensajes se cambian una vez.
      await tocar(t, find.text('Cambiar mensajes'));
      await foto(t, 'mensajes-$n');
      await t.enterText(
        find.byKey(const Key('mensaje-tarde')),
        '{familia}: {estudiante} llegó tarde el {fecha}.',
      );
      await tocar(t, find.text('Guardar mensajes'));
      await tocar(t, find.textContaining('Avisar a la familia de'));
      await tocar(t, find.textContaining('Avisar a la familia de'));
      expect(chats, hasLength(2));
      expect(chats.first, contains('faltó a la clase de Química'));
      expect(chats.last, contains('llegó tarde el '));
      expect(chats.join(), isNot(contains('{')));
      expect(find.text('Las 2 familias fueron avisadas.'), findsOneWidget);
      await tocar(t, find.byTooltip('Cerrar'));
      await tocar(t, find.text('Avisar (3)'));
      expect(find.text('Las 2 familias fueron avisadas.'), findsOneWidget);
      await cerrar(t);
    });

    testWidgets('trabajo $n', (t) async {
      final c = await preparar(t, tam, dpr);
      final chats = <String>[];
      abrirChat = (cel, texto) async {
        chats.add(texto);
        return true;
      };
      await t.runAsync(() async {
        await app.db.guardarPeriodoRegistro(c.curso.id, 1);
        final l = await app.db.verEstudiantes(c.curso.id).first;
        final col = (await app.db.verColumnas(c.curso.id, 1).first).firstWhere(
          (x) => x.codigo == 'F1',
        );
        for (final i in [0, 2]) {
          await app.db.ponerNota(col.id, l[i].id, null);
        }
      });
      await t.pumpWidget(_app(RegistroCurso(datos: c)));
      await esperar(t, 20);
      if (n != 'pc') {
        await tocar(t, find.textContaining('C2').first);
      }
      await tocar(t, find.text('F1').first);
      await tocar(t, find.text('Avisar a quienes no lo presentaron'));
      expect(find.text('Agregar estudiante'), findsOneWidget);
      await foto(t, 'trabajo-$n');
      expect(find.byTooltip('Sí lo presentó'), findsNWidgets(2));
      await tocar(t, find.byTooltip('Sí lo presentó').first);
      await tocar(t, find.textContaining('Avisar a la familia de'));
      expect(chats.single, contains('no presentó el trabajo «'));
      expect(find.text('Familia avisada.'), findsOneWidget);
      await cerrar(t);
    });
  }
}
