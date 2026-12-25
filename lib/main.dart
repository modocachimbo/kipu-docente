import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'data/colores_notas.dart';
import 'data/copias.dart';
import 'data/cuenta.dart';
import 'data/database.dart';
import 'data/preferencias.dart';
import 'data/recordatorios.dart';
import 'screens/bienvenida.dart';
import 'screens/clave.dart';
import 'screens/entrada.dart';
import 'screens/pin.dart' show PantallaBloqueo;
import 'screens/shell.dart';
import 'theme.dart';

/// Base de datos de la app. Las capturas y pruebas la cambian por una en
/// memoria antes de abrir cualquier pantalla.
KipuDb db = KipuDb();

/// Para mostrar los avisos de Mi diario sobre cualquier pantalla.
final mensajero = GlobalKey<ScaffoldMessengerState>();

void _mostrarAviso() {
  final a = recordatorios.enApp.value;
  if (a == null) return;
  mensajero.currentState
    ?..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        duration: const Duration(seconds: 12),
        behavior: SnackBarBehavior.floating,
        content: Text('${a.titulo}\n${a.cuerpo}'),
        action: SnackBarAction(label: 'OK', onPressed: () {}),
      ),
    );
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Todo a la vez para abrir más rápido.
  final r = await Future.wait<Object?>([
    initializeDateFormatting('es_PE'),
    db.leerAjuste('estilo'),
    db.leerAjuste(claveLetra),
    db.hayPin(),
    db.leerAjuste(claveSesion),
    db.leerAjuste(claveColoresNotas),
  ]);
  estiloActual.value = estiloPorId(r[1] as String?);
  escalaLetra.value = escalaDeTexto(r[2] as String?);
  appBloqueada.value = r[3] == true && r[4] == '1';
  coloresNotas.value = ColoresNotas.deTexto(r[5] as String?);
  // Los avisos no deben impedir que abra la app.
  recordatorios.enApp.addListener(_mostrarAviso);
  unawaited(recordatorios.iniciar(db).catchError((_) {}));
  // Copias de seguridad automáticas (y Google Drive si está conectado).
  unawaited(copias.iniciar(db).catchError((_) {}));
  runApp(const KipuApp());
}

class KipuApp extends StatelessWidget {
  const KipuApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<KipuEstilo>(
      valueListenable: estiloActual,
      builder: (context, estilo, _) => MaterialApp(
        key: ValueKey(estilo.id), // reconstruye todo al cambiar de color
        title: 'Kipu Docente',
        scaffoldMessengerKey: mensajero,
        debugShowCheckedModeBanner: false,
        theme: kipuTema(),
        locale: const Locale('es', 'PE'),
        supportedLocales: const [Locale('es', 'PE'), Locale('es')],
        localizationsDelegates: const [
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        builder: (context, child) => _Envoltura(child: child!),
        home: const _Puerta(),
      ),
    );
  }
}

/// Tamaño de letra elegido y bloqueo con PIN (Configuración › Más ajustes).
class _Envoltura extends StatefulWidget {
  final Widget child;
  const _Envoltura({required this.child});

  @override
  State<_Envoltura> createState() => _EnvolturaState();
}

class _EnvolturaState extends State<_Envoltura> with WidgetsBindingObserver {
  DateTime? _salio;
  final _sesion = db.verSesion();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  /// Si Kipu estuvo en segundo plano más de un minuto, vuelve a pedir el PIN.
  @override
  void didChangeAppLifecycleState(AppLifecycleState estado) {
    if (estado == AppLifecycleState.paused) {
      _salio ??= DateTime.now();
    } else if (estado == AppLifecycleState.resumed) {
      final salio = _salio;
      _salio = null;
      if (salio != null &&
          DateTime.now().difference(salio) > const Duration(minutes: 1)) {
        db.hayPin().then((hay) {
          if (hay) appBloqueada.value = true;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<double>(
      valueListenable: escalaLetra,
      builder: (context, escala, _) => MediaQuery(
        // Se suma a la letra que el docente ya eligió en su celular.
        data: MediaQuery.of(context).copyWith(
          textScaler: TextScaler.linear(
            MediaQuery.textScalerOf(context).scale(1) * escala,
          ),
        ),
        child: ValueListenableBuilder<bool>(
          valueListenable: appBloqueada,
          builder: (context, bloqueada, _) => StreamBuilder<bool>(
            stream: _sesion,
            builder: (context, sesion) => Stack(
              children: [
                widget.child,
                if (bloqueada && sesion.data == true)
                  const Positioned.fill(child: PantallaBloqueo()),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Orden de entrada: cuenta → prueba o plan → perfil → Kipu.
class _Puerta extends StatelessWidget {
  const _Puerta();

  /// Mientras se abre la base de datos: el mismo índigo y logo de la
  /// pantalla de carga del sistema, para que no se note el cambio.
  static final _cargando = Scaffold(
    backgroundColor: const Color(0xFF4F5BD5),
    body: Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SvgPicture.asset(
            'assets/logo/kipu-logo-horizontal-blanco.svg',
            height: 64,
            semanticsLabel: 'Kipu Docente',
          ),
          const SizedBox(height: 28),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: const SizedBox(
              width: 140,
              child: LinearProgressIndicator(
                minHeight: 4,
                color: Colors.white,
                backgroundColor: Color(0x40FFFFFF),
              ),
            ),
          ),
        ],
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<bool>(
      stream: db.verSesion(),
      builder: (context, sesion) {
        if (!sesion.hasData) return _cargando;
        if (!sesion.data!) return const Entrada();
        return StreamBuilder<Plan?>(
          stream: db.verPlan(),
          builder: (context, plan) {
            if (plan.connectionState == ConnectionState.waiting) {
              return _cargando;
            }
            if (cobrosActivos && plan.data == null) {
              return const ElegirPlan();
            }
            return StreamBuilder<String?>(
              stream: db.verAjuste('nombre'),
              builder: (context, nombre) {
                if (nombre.connectionState == ConnectionState.waiting) {
                  return _cargando;
                }
                if ((nombre.data ?? '').isEmpty) {
                  return const CompletarPerfil();
                }
                return StreamBuilder<Cuenta?>(
                  stream: db.verCuenta(),
                  builder: (context, cuenta) {
                    if (cuenta.connectionState == ConnectionState.waiting &&
                        !cuenta.hasData) {
                      return _cargando;
                    }
                    final c = cuenta.data;
                    return c != null && c.tieneClave && !c.tienePregunta
                        ? const ProtegerCuenta()
                        : const Shell();
                  },
                );
              },
            );
          },
        );
      },
    );
  }
}
