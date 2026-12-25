import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:intl/intl.dart';

import '../data/cuenta.dart';
import '../data/frases.dart';
import '../data/preferencias.dart';
import '../main.dart';
import '../theme.dart';
import '../widgets/kipu_icono.dart';

/// Pide el PIN en una pantalla aparte; true si es correcto.
Future<bool?> pedirPin(BuildContext context, String titulo) =>
    Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => _MarcoPin(
          onVolver: () => Navigator.pop(context),
          child: TecladoPin(
            titulo: titulo,
            onCompleto: (pin) async {
              final ok = await db.pinCorrecto(pin);
              if (ok && context.mounted) Navigator.pop(context, true);
              return ok ? null : 'PIN incorrecto';
            },
          ),
        ),
      ),
    );

/// Escribir el PIN nuevo dos veces.
class NuevoPin extends StatefulWidget {
  const NuevoPin({super.key});

  @override
  State<NuevoPin> createState() => _NuevoPinState();
}

class _NuevoPinState extends State<NuevoPin> {
  String? _primero;
  String? _error;

  @override
  Widget build(BuildContext context) {
    return _MarcoPin(
      onVolver: () => Navigator.pop(context),
      child: TecladoPin(
        key: ValueKey(_primero == null),
        error: _error,
        titulo: _primero == null
            ? 'Elige un PIN de 4 números'
            : 'Repite tu PIN',
        onCompleto: (pin) async {
          if (_primero == null) {
            setState(() {
              _primero = pin;
              _error = null;
            });
            return null;
          }
          if (pin != _primero) {
            // Vuelve al primer paso, que es otro teclado: el aviso va con él.
            setState(() {
              _primero = null;
              _error = 'No coinciden. Empieza de nuevo';
            });
            return null;
          }
          Navigator.pop(context, pin);
          return null;
        },
      ),
    );
  }
}

/// Pantalla que tapa Kipu hasta escribir el PIN. Está encima del Navigator
/// de la app, así que no abre ventanas ni usa Tooltip: la confirmación va en
/// la misma pantalla.
class PantallaBloqueo extends StatefulWidget {
  const PantallaBloqueo({super.key});

  @override
  State<PantallaBloqueo> createState() => _PantallaBloqueoState();
}

class _PantallaBloqueoState extends State<PantallaBloqueo> {
  bool _olvido = false;

  @override
  Widget build(BuildContext context) => _MarcoPin(
    child: _olvido
        ? _Olvido(onVolver: () => setState(() => _olvido = false))
        : TecladoPin(
            titulo: 'Escribe tu PIN',
            bloqueo: true,
            onOlvido: () => setState(() => _olvido = true),
            onCompleto: (pin) async {
              if (await db.pinCorrecto(pin)) {
                appBloqueada.value = false;
                return null;
              }
              return 'PIN incorrecto';
            },
          ),
  );
}

class _Olvido extends StatelessWidget {
  final VoidCallback onVolver;
  const _Olvido({required this.onVolver});

  @override
  Widget build(BuildContext context) {
    final c = _Tonos.of(context);
    final forma = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(16),
    );
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 340),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: Container(
              width: 68,
              height: 68,
              decoration: BoxDecoration(color: c.tecla, shape: BoxShape.circle),
              child: Center(
                child: KipuIcon(KipuIcono.llave, size: 30, color: c.texto),
              ),
            ),
          ),
          const SizedBox(height: 18),
          Text(
            '¿Olvidaste tu PIN?',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w700,
              color: c.texto,
            ),
          ),
          const SizedBox(height: 10),
          Text(
            'Se cerrará tu sesión y se quitará el PIN. Para volver a entrar '
            'necesitas el correo y la contraseña de tu cuenta. Tus datos se '
            'quedan en este equipo.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 14.5, height: 1.45, color: c.suave),
          ),
          const SizedBox(height: 24),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: c.boton,
              foregroundColor: c.enBoton,
              padding: const EdgeInsets.symmetric(vertical: 17),
              shape: forma,
            ),
            onPressed: () async {
              await db.quitarPin();
              await db.cerrarSesion();
            },
            child: const Text('Cerrar sesión'),
          ),
          const SizedBox(height: 8),
          TextButton(
            style: TextButton.styleFrom(
              foregroundColor: c.texto,
              padding: const EdgeInsets.symmetric(vertical: 17),
              shape: forma,
            ),
            onPressed: onVolver,
            child: const Text('Volver'),
          ),
        ],
      ),
    );
  }
}

/// Colores del teclado: blancos sobre el fondo de color (celular) u oscuros
/// dentro de la tarjeta blanca (computadora).
class _Tonos extends InheritedWidget {
  final bool tarjeta;
  const _Tonos({required this.tarjeta, required super.child});

  static _Tonos of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_Tonos>()!;

  Color get texto => tarjeta ? KipuColores.tinta : Colors.white;
  Color get suave =>
      tarjeta ? KipuColores.gris : Colors.white.withValues(alpha: .8);
  Color get tecla =>
      tarjeta ? KipuColores.fondo : Colors.white.withValues(alpha: .15);
  Color get punto => tarjeta ? KipuColores.morado : Colors.white;
  Color get boton => tarjeta ? KipuColores.morado : Colors.white;
  Color get enBoton => tarjeta ? Colors.white : KipuColores.moradoOscuro;

  @override
  bool updateShouldNotify(_Tonos old) => old.tarjeta != tarjeta;
}

/// Fondo de color con el logo. En la computadora, a la izquierda van la hora y
/// el saludo, y a la derecha el teclado en una tarjeta.
class _MarcoPin extends StatelessWidget {
  final Widget child;
  final VoidCallback? onVolver;
  const _MarcoPin({required this.child, this.onVolver});

  @override
  Widget build(BuildContext context) {
    final tam = MediaQuery.sizeOf(context);
    final ancho = tam.width >= 900 && tam.height >= 560;
    final contenido = _Tonos(
      tarjeta: ancho,
      child: ancho
          ? Row(
              children: [
                const Expanded(flex: 11, child: _PanelHora()),
                Expanded(
                  flex: 9,
                  child: Center(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.fromLTRB(12, 24, 40, 24),
                      child: Container(
                        constraints: const BoxConstraints(maxWidth: 430),
                        width: double.infinity,
                        padding: const EdgeInsets.fromLTRB(28, 32, 28, 24),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(32),
                          boxShadow: const [
                            BoxShadow(
                              color: Color(0x33101342),
                              blurRadius: 50,
                              offset: Offset(0, 20),
                            ),
                          ],
                        ),
                        child: Center(heightFactor: 1, child: child),
                      ),
                    ),
                  ),
                ),
              ],
            )
          : Column(
              children: [
                const SizedBox(height: 18),
                const _Logo(alto: 34),
                Expanded(
                  child: Center(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 20,
                        vertical: 12,
                      ),
                      child: child,
                    ),
                  ),
                ),
              ],
            ),
    );
    return Scaffold(
      backgroundColor: KipuColores.moradoOscuro,
      body: AnnotatedRegion<SystemUiOverlayStyle>(
        value: SystemUiOverlayStyle.light,
        child: Stack(
          children: [
            const Positioned.fill(child: _Fondo()),
            Positioned.fill(child: SafeArea(child: contenido)),
            if (onVolver != null)
              Positioned(
                left: 12,
                top: 12,
                child: SafeArea(
                  child: Material(
                    color: Colors.white.withValues(alpha: .16),
                    borderRadius: BorderRadius.circular(13),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(13),
                      onTap: onVolver,
                      child: Semantics(
                        label: 'Volver',
                        button: true,
                        child: const SizedBox(
                          width: 42,
                          height: 42,
                          child: Center(
                            child: KipuIcon(
                              KipuIcono.izquierda,
                              size: 20,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Degradado con el color elegido por el docente y círculos suaves.
class _Fondo extends StatelessWidget {
  const _Fondo();

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          Color.lerp(KipuColores.morado, Colors.white, .1)!,
          KipuColores.morado,
          Color.lerp(KipuColores.moradoOscuro, Colors.black, .18)!,
        ],
      ),
    ),
    child: const CustomPaint(painter: _Circulos()),
  );
}

class _Circulos extends CustomPainter {
  const _Circulos();

  @override
  void paint(Canvas canvas, Size s) {
    final p = Paint()..color = Colors.white.withValues(alpha: .06);
    final r = math.max(s.width, s.height);
    canvas
      ..clipRect(Offset.zero & s)
      ..drawCircle(Offset(s.width * .02, s.height * .06), r * .24, p)
      ..drawCircle(Offset(s.width * 1.02, s.height * .34), r * .2, p)
      ..drawCircle(Offset(s.width * .3, s.height * 1.04), r * .3, p);
  }

  @override
  bool shouldRepaint(_Circulos old) => false;
}

class _Logo extends StatelessWidget {
  final double alto;
  const _Logo({required this.alto});

  @override
  Widget build(BuildContext context) => SvgPicture.asset(
    'assets/logo/kipu-logo-horizontal-blanco.svg',
    height: alto,
    semanticsLabel: 'Kipu Docente',
  );
}

/// Lado izquierdo en la computadora: hora, fecha, saludo y la frase del día.
class _PanelHora extends StatefulWidget {
  const _PanelHora();

  @override
  State<_PanelHora> createState() => _PanelHoraState();
}

class _PanelHoraState extends State<_PanelHora> {
  late final Timer _reloj;

  @override
  void initState() {
    super.initState();
    _reloj = Timer.periodic(const Duration(seconds: 5), (_) => setState(() {}));
  }

  @override
  void dispose() {
    _reloj.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ahora = DateTime.now();
    final fecha = DateFormat("EEEE d 'de' MMMM", 'es_PE').format(ahora);
    return Stack(
      children: [
        // La profesora o el profesor, apoyado en el borde de abajo.
        Positioned(
          right: 24,
          bottom: 0,
          height: MediaQuery.sizeOf(context).height * .62,
          child: _DatosDocente(
            builder: (context, _, profesora) => Image.asset(
              profesora
                  ? 'assets/img/profesora.png'
                  : 'assets/img/profesor.png',
              fit: BoxFit.contain,
              alignment: Alignment.bottomCenter,
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(56, 40, 24, 40),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const _Logo(alto: 44),
              const Spacer(),
              Text(
                DateFormat('H:mm').format(ahora),
                style: const TextStyle(
                  fontSize: 104,
                  height: 1,
                  fontWeight: FontWeight.w700,
                  color: Colors.white,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                fecha[0].toUpperCase() + fecha.substring(1),
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w500,
                  color: Colors.white.withValues(alpha: .85),
                ),
              ),
              const Spacer(),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 300),
                child: Text(
                  fraseDelDia(ahora),
                  style: TextStyle(
                    fontSize: 16,
                    height: 1.4,
                    color: Colors.white.withValues(alpha: .85),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Primer nombre del docente y si es profesora.
class _DatosDocente extends StatelessWidget {
  final Widget Function(BuildContext context, String nombre, bool profesora)
  builder;
  const _DatosDocente({required this.builder});

  @override
  Widget build(BuildContext context) => StreamBuilder<String?>(
    stream: db.verAjuste('nombre'),
    builder: (context, nombre) => StreamBuilder<String?>(
      stream: db.verAjuste('genero'),
      builder: (context, genero) {
        final n = (nombre.data ?? '').trim().split(' ').first;
        return builder(
          context,
          n.isEmpty ? n : n[0].toUpperCase() + n.substring(1).toLowerCase(),
          genero.data == 'profesora',
        );
      },
    ),
  );
}

/// Foto del docente en un círculo con el candado.
class _Foto extends StatelessWidget {
  final bool profesora;
  final double tam;
  const _Foto({required this.profesora, required this.tam});

  @override
  Widget build(BuildContext context) => SizedBox(
    width: tam,
    height: tam,
    child: Stack(
      clipBehavior: Clip.none,
      children: [
        Container(
          padding: const EdgeInsets.all(4),
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: _Tonos.of(context).tarjeta
                ? KipuColores.morado
                : Colors.white,
          ),
          child: Container(
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: KipuColores.moradoClaro,
            ),
            clipBehavior: Clip.antiAlias,
            child: Transform.scale(
              scale: 2.6,
              alignment: const Alignment(0, -0.82),
              child: Image.asset(
                profesora
                    ? 'assets/img/profesora.png'
                    : 'assets/img/profesor.png',
                width: tam,
                height: tam,
                fit: BoxFit.contain,
              ),
            ),
          ),
        ),
        Positioned(
          right: -4,
          bottom: -2,
          child: Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: const Color(0xFFFF9500),
              border: Border.all(color: Colors.white, width: 2.5),
            ),
            child: const Center(
              child: KipuIcon(KipuIcono.candado, size: 15, color: Colors.white),
            ),
          ),
        ),
      ],
    ),
  );
}

/// Saludo, puntos y teclado numérico. [onCompleto] devuelve un error para
/// mostrar o null si el PIN se aceptó.
class TecladoPin extends StatefulWidget {
  final String titulo;
  final Future<String?> Function(String pin) onCompleto;

  /// Aviso que se muestra desde el inicio.
  final String? error;

  /// Es la pantalla que tapa Kipu.
  final bool bloqueo;
  final VoidCallback? onOlvido;
  const TecladoPin({
    super.key,
    required this.titulo,
    required this.onCompleto,
    this.error,
    this.bloqueo = false,
    this.onOlvido,
  });

  @override
  State<TecladoPin> createState() => _TecladoPinState();
}

class _TecladoPinState extends State<TecladoPin>
    with SingleTickerProviderStateMixin {
  static const _largo = 4;
  String _pin = '';
  late String? _error = widget.error;
  bool _ocupado = false;

  /// Sacude los puntos cuando el PIN no es correcto.
  late final _sacudir = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 420),
  );

  @override
  void initState() {
    super.initState();
    HardwareKeyboard.instance.addHandler(_teclado);
    if (widget.error != null) _sacudir.forward(from: 0);
    // Que un campo que quedó abierto detrás no reciba los números.
    if (widget.bloqueo) FocusManager.instance.primaryFocus?.unfocus();
  }

  @override
  void dispose() {
    HardwareKeyboard.instance.removeHandler(_teclado);
    _sacudir.dispose();
    super.dispose();
  }

  /// En la computadora también se escribe con el teclado. No usa el foco,
  /// porque el bloqueo está fuera del Navigator y la pantalla de atrás se lo
  /// quita.
  bool _teclado(KeyEvent e) {
    if (e is! KeyDownEvent || (appBloqueada.value && !widget.bloqueo)) {
      return false;
    }
    if (e.logicalKey == LogicalKeyboardKey.backspace) {
      _tecla('<');
      return true;
    }
    final c = e.character ?? '';
    if (!RegExp(r'^[0-9]$').hasMatch(c)) return false;
    _tecla(c);
    return true;
  }

  Future<void> _tecla(String t) async {
    if (_ocupado) return;
    setState(() {
      _error = null;
      if (t == '<') {
        if (_pin.isNotEmpty) _pin = _pin.substring(0, _pin.length - 1);
      } else if (_pin.length < _largo) {
        _pin += t;
      }
    });
    if (_pin.length < _largo) return;
    _ocupado = true;
    final error = await widget.onCompleto(_pin);
    if (!mounted) return;
    setState(() {
      _ocupado = false;
      _pin = '';
      _error = error;
    });
    if (error != null) _sacudir.forward(from: 0);
  }

  @override
  Widget build(BuildContext context) {
    final c = _Tonos.of(context);
    // En pantallas bajas todo se achica para que entre sin deslizar.
    final alto = MediaQuery.sizeOf(context).height;
    final tam = alto < 680 ? 56.0 : (alto < 800 ? 66.0 : 74.0);
    final rojo = c.tarjeta ? const Color(0xFFD0384E) : const Color(0xFFFFD0D6);
    Widget tecla(String t) => Padding(
      padding: EdgeInsets.symmetric(
        horizontal: tam * .15,
        vertical: tam * .085,
      ),
      child: SizedBox(
        width: tam,
        height: tam,
        child: t.isEmpty
            ? null
            : Material(
                color: t == '<' ? Colors.transparent : c.tecla,
                shape: const CircleBorder(),
                child: InkWell(
                  customBorder: const CircleBorder(),
                  onTap: () => _tecla(t),
                  child: Center(
                    child: t == '<'
                        ? Semantics(
                            label: 'Borrar',
                            child: KipuIcon(
                              KipuIcono.deshacer,
                              size: 26,
                              color: c.texto,
                            ),
                          )
                        : MediaQuery.withNoTextScaling(
                            child: Text(
                              t,
                              style: TextStyle(
                                fontSize: tam * .38,
                                height: 1.1,
                                fontWeight: FontWeight.w600,
                                color: c.texto,
                              ),
                            ),
                          ),
                  ),
                ),
              ),
      ),
    );
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        _DatosDocente(
          builder: (context, nombre, profesora) => Column(
            children: [
              if (alto >= 600) ...[
                _Foto(profesora: profesora, tam: alto < 800 ? 82 : 100),
                const SizedBox(height: 14),
              ],
              if (widget.bloqueo)
                Text(
                  [
                    saludoDeHora(DateTime.now()),
                    if (nombre.isNotEmpty) nombre,
                  ].join(', '),
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 23,
                    height: 1.2,
                    fontWeight: FontWeight.w700,
                    color: c.texto,
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 4),
        Text(
          widget.titulo,
          textAlign: TextAlign.center,
          style: widget.bloqueo
              ? TextStyle(fontSize: 15.5, color: c.suave)
              : TextStyle(
                  fontSize: 21,
                  fontWeight: FontWeight.w700,
                  color: c.texto,
                ),
        ),
        const SizedBox(height: 16),
        AnimatedBuilder(
          animation: _sacudir,
          builder: (_, hijo) => Transform.translate(
            offset: Offset(
              math.sin(_sacudir.value * math.pi * 6) *
                  10 *
                  (1 - _sacudir.value),
              0,
            ),
            child: hijo,
          ),
          child: Semantics(
            label: '${_pin.length} de $_largo números escritos',
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (var i = 0; i < _largo; i++)
                  SizedBox(
                    width: 34,
                    height: 22,
                    child: Center(
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 140),
                        width: i < _pin.length ? 20 : 15,
                        height: i < _pin.length ? 20 : 15,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: i < _pin.length
                              ? c.punto
                              : c.punto.withValues(alpha: .12),
                          border: Border.all(
                            color: _error == null ? c.punto : rojo,
                            width: 2,
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
        ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 32),
          child: Center(
            heightFactor: 1,
            child: Text(
              _error ?? '',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: rojo,
              ),
            ),
          ),
        ),
        for (final fila in const [
          ['1', '2', '3'],
          ['4', '5', '6'],
          ['7', '8', '9'],
          ['', '0', '<'],
        ])
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [for (final t in fila) tecla(t)],
          ),
        if (widget.onOlvido != null) ...[
          const SizedBox(height: 6),
          TextButton(
            style: TextButton.styleFrom(
              foregroundColor: c.tarjeta ? KipuColores.morado : Colors.white,
            ),
            onPressed: widget.onOlvido,
            child: const Text('¿Olvidaste tu PIN?'),
          ),
        ],
      ],
    );
  }
}
