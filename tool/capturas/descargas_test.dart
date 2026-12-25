// Capturas y pruebas de las descargas: planificación, examen y asistencia.
// Se generan con: flutter test tool/capturas --update-goldens
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:file_picker_platform_interface/file_picker_platform_interface.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:kipu/data/academico.dart';
import 'package:kipu/data/database.dart';
import 'package:kipu/data/demo.dart';
import 'package:kipu/data/instrumentos.dart';
import 'package:kipu/data/instrumentos_ejemplos.dart';
import 'package:kipu/data/planificacion.dart';
import 'package:kipu/main.dart' as app;
import 'package:kipu/screens/asistencia.dart';
import 'package:kipu/screens/evaluacion.dart';
import 'package:kipu/screens/planificacion_exportar.dart';
import 'package:kipu/theme.dart';
import 'package:kipu/widgets/descarga.dart';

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

/// Guarda en memoria lo que la app manda a descargar.
class _Archivos extends FilePickerPlatform {
  final guardados = <(String, Uint8List)>[];

  @override
  Future<Uri?> saveFile({
    required String fileName,
    required Uint8List bytes,
    required String mimeType,
    String? dialogTitle,
    String? initialDirectory,
    Function(FilePickerStatus)? onFileSaving,
    WindowsOptions windowsOptions = const WindowsOptions(),
    LinuxOptions linuxOptions = const LinuxOptions(),
    WebOptions webOptions = const WebOptions(),
  }) async {
    guardados.add((fileName, bytes));
    return Uri.file('/tmp/$fileName');
  }
}

void main() {
  late _Archivos archivos;
  setUp(() => FilePickerPlatform.instance = archivos = _Archivos());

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

  for (final (donde, tam, dpr) in [('pc', pc, 1.5), ('celular', cel, 2.0)]) {
    testWidgets('$donde: descargar planificación', (t) async {
      late CursoConColegio curso;
      late List<Periodo> periodos;
      late Unidad unidad;
      late int anio;
      await t.runAsync(() async {
        app.db = KipuDb(NativeDatabase.memory());
        await cargarDatosDeEjemplo(app.db);
        anio = await app.db.verAnioActivo().first;
        periodos = (await app.db.verConfigAcademica(anio).first).periodos;
        for (final c in await app.db.verCursos().first) {
          final u = await app.db.verUnidades(c.curso.id, anio).first;
          if (u.isEmpty) continue;
          curso = c;
          unidad = u.first;
          break;
        }
      });
      await con(
        t,
        tam,
        dpr,
        (c) => descargarUnidades(
          c,
          curso: curso,
          privado: false,
          anio: anio,
          periodos: periodos,
          unidad: unidad,
        ),
      );
      await foto(t, 'descarga-$donde-planificacion');
      await tocar(t, find.text('Excel'));
      await foto(t, 'descarga-$donde-planificacion-excel');
      await tocar(t, find.text('Descargar Excel'));
      await esperar(t, 20);
      expect(archivos.guardados.single.$1, endsWith('.xlsx'));
      expect(archivos.guardados.single.$2, isNotEmpty);
      expect(find.text('Descargar planificación'), findsNothing);
      expect(find.text('Planificación: Excel descargado'), findsOneWidget);
      await cerrar(t);
    });

    testWidgets('$donde: descargar examen', (t) async {
      debugDisableShadows = false;
      t.view.physicalSize = tam * dpr;
      t.view.devicePixelRatio = dpr;
      addTearDown(t.view.reset);
      await t.runAsync(() async {
        app.db = KipuDb(NativeDatabase.memory());
        await cargarDatosDeEjemplo(app.db);
      });
      await t.pumpWidget(_app(const PantallaEvaluacion()));
      await esperar(t);
      await tocar(t, find.textContaining('Privado').first);
      final examen = ejemplosInstrumentos.firstWhere(
        (e) => e.tipo == TipoInstrumento.prueba,
      );
      final lista = find
          .descendant(
            of: find.byType(ListView).last,
            matching: find.byType(Scrollable),
          )
          .first;
      final area = find.text(examen.area.isEmpty ? 'General' : examen.area);
      await t.scrollUntilVisible(area, 200, scrollable: lista);
      await tocar(t, area);
      await t.scrollUntilVisible(
        find.text(examen.nombre),
        200,
        scrollable: lista,
      );
      await tocar(t, find.text(examen.nombre));
      await tocar(t, find.text('Descargar PDF'));
      await foto(t, 'descarga-$donde-examen');
      await cerrar(t);
    });
  }

  for (final (donde, tam, dpr) in [('pc', pc, 1.5), ('celular', cel, 2.0)]) {
    testWidgets('$donde: descargar asistencia', (t) async {
      debugDisableShadows = false;
      t.view.physicalSize = tam * dpr;
      t.view.devicePixelRatio = dpr;
      addTearDown(t.view.reset);
      await t.runAsync(() async {
        app.db = KipuDb(NativeDatabase.memory());
        await cargarDatosDeEjemplo(app.db);
      });
      await t.pumpWidget(_app(const PantallaAsistencia()));
      await esperar(t);
      await tocar(
        t,
        donde == 'pc' ? find.text('Historial') : find.byTooltip('Historial'),
      );
      await tocar(t, find.text('Descargar').first);
      await foto(t, 'descarga-$donde-asistencia');
      await cerrar(t);
    });
  }

  testWidgets('si falla, avisa y deja intentar otra vez', (t) async {
    var veces = 0;
    await con(
      t,
      cel,
      1,
      (c) => descargarArchivo(
        c,
        nombre: 'prueba',
        tipo: TipoArchivo.pdf,
        que: 'Prueba',
        crear: () async {
          if (veces++ == 0) throw 'error';
          return Uint8List(3);
        },
      ),
    );
    expect(find.textContaining('No se pudo descargar el PDF'), findsOneWidget);
    await t.tap(find.text('abrir'));
    await esperar(t, 15);
    expect(find.text('Prueba: PDF descargado'), findsOneWidget);
    expect(archivos.guardados.single.$1, 'prueba.pdf');
    await cerrar(t);
  });
}
