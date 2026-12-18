// Capturas del panel «Para hoy» (no es una prueba normal).
// Se generan con: flutter test tool/capturas/para_hoy_test.dart --update-goldens
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:kipu/data/database.dart';
import 'package:kipu/theme.dart';
import 'package:kipu/widgets/para_hoy.dart';

Evento _e(int id, String? hora, String titulo, String tipo, String? et) =>
    Evento(
      id: id,
      fecha: '2026-12-18',
      hora: hora,
      titulo: titulo,
      etiqueta: et,
      tipo: tipo,
    );

final _eventos = [
  _e(1, null, 'FERNÁNDEZ Rodrigo', 'cumple', '1.° año A · Química'),
  _e(2, null, 'HUAMÁN Santiago', 'cumple', '1.° año A · Química'),
  _e(3, '08:00', 'Entrega de libretas', 'entrega', '5.° B · Química'),
  _e(
    4,
    '12:00',
    'Entrega de carpeta pedagógica a dirección',
    'tarea',
    'Elite School',
  ),
  _e(
    5,
    '15:30',
    'Simulacro de evaluación',
    'examen',
    '1.° a 5.° · Nikola Tesla',
  ),
  _e(6, '17:00', 'Reunión con padres de 3.° A', 'reunion', 'Elite School'),
];

Future<void> _foto(
  WidgetTester t,
  Size s,
  String nombre,
  List<Evento> ev,
) async {
  t.view.physicalSize = s * 2;
  t.view.devicePixelRatio = 2;
  addTearDown(t.view.reset);
  await t.pumpWidget(
    MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: kipuTema(),
      locale: const Locale('es', 'PE'),
      supportedLocales: const [Locale('es', 'PE')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      home: Scaffold(
        backgroundColor: const Color(0x661F1B2E),
        body: Center(
          child: Container(
            width: 460,
            margin: const EdgeInsets.all(14),
            padding: const EdgeInsets.only(top: 18, bottom: 8),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(28),
            ),
            child: PanelParaHoy(
              eventos: ev,
              ahora: DateTime(2026, 12, 18, 15, 5),
              onCerrar: () {},
              onCalendario: () {},
            ),
          ),
        ),
      ),
    ),
  );
  await t.pumpAndSettle();
  await expectLater(find.byType(Scaffold), matchesGoldenFile(nombre));
}

void main() {
  setUpAll(() async {
    await initializeDateFormatting('es');
    final f = FontLoader('Outfit');
    for (final n in ['Regular', 'Medium', 'SemiBold', 'Bold', 'ExtraBold']) {
      f.addFont(rootBundle.load('assets/fonts/Outfit-$n.ttf'));
    }
    await f.load();
  });
  testWidgets(
    'pc',
    (t) => _foto(t, const Size(620, 760), 'para-hoy-pc.png', _eventos),
  );
  testWidgets(
    'celular',
    (t) => _foto(t, const Size(390, 800), 'para-hoy-celular.png', _eventos),
  );
  testWidgets(
    'todos los tipos',
    (t) => _foto(t, const Size(620, 900), 'para-hoy-tipos.png', [
      _e(1, null, 'Cumpleaños', 'cumple', 'Estudiante'),
      _e(2, '07:00', 'Tarea', 'tarea', null),
      _e(3, '08:00', 'Reunión', 'reunion', null),
      _e(4, '09:00', 'Entrega de notas', 'entrega', null),
      _e(5, '10:00', 'Examen', 'examen', null),
      _e(6, '11:00', 'Actividad del colegio', 'actividad', null),
      _e(7, null, 'Feriado / sin clases', 'feriado', null),
      _e(8, '12:00', 'Otro', 'otro', null),
    ]),
  );
  testWidgets(
    'vacio',
    (t) => _foto(t, const Size(620, 420), 'para-hoy-vacio.png', const []),
  );
}
