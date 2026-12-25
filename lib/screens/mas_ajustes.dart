import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../data/cuenta.dart';
import '../data/preferencias.dart';
import '../main.dart';
import '../theme.dart';
import '../widgets/cuadrito.dart';
import '../widgets/kipu_icono.dart';

/// Configuración › General › Más ajustes: tamaño de letra y PIN.
class MasAjustes extends StatelessWidget {
  const MasAjustes({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Más ajustes')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
        children: [
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 640),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _Caja(
                    icono: KipuIcono.notas,
                    color: const Color(0xFF2F7BFF),
                    titulo: 'Tamaño de letra',
                    detalle: 'Cambia la letra de toda la app',
                    child: ValueListenableBuilder<double>(
                      valueListenable: escalaLetra,
                      builder: (context, escala, _) => Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          _Tamanos(escala: escala),
                          const SizedBox(height: 14),
                          const _Muestra(),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  StreamBuilder<bool>(
                    stream: db.verHayPin(),
                    builder: (context, snap) {
                      final hay = snap.data ?? false;
                      return _Caja(
                        icono: KipuIcono.candado,
                        color: const Color(0xFF12A58C),
                        titulo: 'Bloqueo con PIN',
                        detalle: hay
                            ? 'Activado: Kipu pide tu PIN al abrirse'
                            : 'Pide 4 números al abrir Kipu, para que nadie '
                                  'más vea las notas de tus estudiantes',
                        child: Wrap(
                          spacing: 10,
                          runSpacing: 10,
                          children: [
                            _Accion(
                              hay ? KipuIcono.editar : KipuIcono.candado,
                              hay ? 'Cambiar PIN' : 'Poner PIN',
                              hay ? ColorAccion.editar : ColorAccion.agregar,
                              () => _ponerPin(context),
                            ),
                            if (hay)
                              _Accion(
                                KipuIcono.borrar,
                                'Quitar PIN',
                                ColorAccion.borrar,
                                () => _quitarPin(context),
                              ),
                          ],
                        ),
                      );
                    },
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _ponerPin(BuildContext context) async {
    final hay = await db.hayPin();
    if (!context.mounted) return;
    if (hay) {
      final ok = await pedirPin(context, 'Escribe tu PIN actual');
      if (ok != true || !context.mounted) return;
    }
    final pin = await Navigator.push<String>(
      context,
      MaterialPageRoute(builder: (_) => const _NuevoPin()),
    );
    if (pin == null) return;
    await db.guardarPin(pin);
    if (context.mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('PIN guardado')));
    }
  }

  Future<void> _quitarPin(BuildContext context) async {
    final ok = await pedirPin(context, 'Escribe tu PIN para quitarlo');
    if (ok != true) return;
    await db.quitarPin();
    if (context.mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('PIN quitado')));
    }
  }
}

/// Los tamaños de letra en un solo bloque, cada «A» en su tamaño.
class _Tamanos extends StatelessWidget {
  final double escala;
  const _Tamanos({required this.escala});

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(4),
    decoration: BoxDecoration(
      color: KipuColores.fondo,
      borderRadius: BorderRadius.circular(16),
    ),
    child: Row(
      children: [
        for (final (nombre, e) in tamanosLetra)
          Expanded(
            child: Builder(
              builder: (context) {
                final on = (escala - e).abs() < .01;
                final color = on ? Colors.white : KipuColores.tinta;
                return Semantics(
                  button: true,
                  selected: on,
                  child: Material(
                    color: on ? KipuColores.morado : Colors.transparent,
                    borderRadius: BorderRadius.circular(12),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(12),
                      onTap: () => db.guardarEscalaLetra(e),
                      // Los botones no crecen con la letra: así no se mueven.
                      child: MediaQuery.withNoTextScaling(
                        child: SizedBox(
                          height: 70,
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              SizedBox(
                                height: 32,
                                child: Center(
                                  child: Text(
                                    'A',
                                    style: TextStyle(
                                      fontSize: 20 * e,
                                      height: 1,
                                      fontWeight: FontWeight.w700,
                                      color: color,
                                    ),
                                  ),
                                ),
                              ),
                              Text(
                                nombre,
                                maxLines: 1,
                                style: TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: on
                                      ? FontWeight.w700
                                      : FontWeight.w500,
                                  color: color,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
      ],
    ),
  );
}

/// Un pedacito del registro para ver cómo queda la letra.
class _Muestra extends StatelessWidget {
  const _Muestra();

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(14),
      border: Border.all(color: const Color(0xFFE6E7F0), width: 1.5),
    ),
    child: const Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Quispe Mamani, Luz',
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
              ),
              Text(
                'Así se verán los textos de Kipu',
                style: TextStyle(fontSize: 13, color: KipuColores.gris),
              ),
            ],
          ),
        ),
        SizedBox(width: 12),
        Text(
          '17',
          style: TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.w700,
            color: Color(0xFF1C9BD8),
          ),
        ),
      ],
    ),
  );
}

/// Botón de fondo suave.
class _Accion extends StatelessWidget {
  final KipuIcono icono;
  final String texto;
  final Color color;
  final VoidCallback onTap;
  const _Accion(this.icono, this.texto, this.color, this.onTap);

  @override
  Widget build(BuildContext context) => Material(
    color: Color.lerp(color, Colors.white, .88),
    borderRadius: BorderRadius.circular(13),
    child: InkWell(
      borderRadius: BorderRadius.circular(13),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            KipuIcon(icono, size: 18, color: color),
            const SizedBox(width: 8),
            Text(
              texto,
              style: TextStyle(
                fontSize: 14.5,
                fontWeight: FontWeight.w600,
                color: color,
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

/// Tarjeta de un ajuste con su ícono de color.
class _Caja extends StatelessWidget {
  final KipuIcono icono;
  final Color color;
  final String titulo;
  final String detalle;
  final Widget child;
  const _Caja({
    required this.icono,
    required this.color,
    required this.titulo,
    required this.detalle,
    required this.child,
  });

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(20),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Cuadrito(icono, color, tam: 42),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    titulo,
                    style: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  Text(
                    detalle,
                    style: const TextStyle(
                      fontSize: 13,
                      color: KipuColores.gris,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        child,
      ],
    ),
  );
}

/// Pide el PIN en una pantalla aparte; true si es correcto.
Future<bool?> pedirPin(BuildContext context, String titulo) =>
    Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => Scaffold(
          appBar: AppBar(),
          body: TecladoPin(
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
class _NuevoPin extends StatefulWidget {
  const _NuevoPin();

  @override
  State<_NuevoPin> createState() => _NuevoPinState();
}

class _NuevoPinState extends State<_NuevoPin> {
  String? _primero;
  String? _error;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(),
      body: TecladoPin(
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
/// de la app, así que no abre ventanas: la confirmación va en la misma
/// pantalla.
class PantallaBloqueo extends StatefulWidget {
  const PantallaBloqueo({super.key});

  @override
  State<PantallaBloqueo> createState() => _PantallaBloqueoState();
}

class _PantallaBloqueoState extends State<PantallaBloqueo> {
  bool _olvido = false;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: _olvido
            ? Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 420),
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const Text(
                          '¿Olvidaste tu PIN?',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 19,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 10),
                        const Text(
                          'Se cerrará tu sesión y se quitará el PIN. Para '
                          'volver a entrar necesitas el correo y la contraseña '
                          'de tu cuenta. Tus datos se quedan en este equipo.',
                          textAlign: TextAlign.center,
                          style: TextStyle(color: KipuColores.gris),
                        ),
                        const SizedBox(height: 20),
                        FilledButton(
                          onPressed: () async {
                            await db.quitarPin();
                            await db.cerrarSesion();
                          },
                          child: const Text('Cerrar sesión'),
                        ),
                        const SizedBox(height: 8),
                        OutlinedButton(
                          onPressed: () => setState(() => _olvido = false),
                          child: const Text('Volver'),
                        ),
                      ],
                    ),
                  ),
                ),
              )
            : Column(
                children: [
                  Expanded(
                    child: TecladoPin(
                      titulo: 'Escribe tu PIN',
                      bloqueo: true,
                      onCompleto: (pin) async {
                        if (await db.pinCorrecto(pin)) {
                          appBloqueada.value = false;
                          return null;
                        }
                        return 'PIN incorrecto';
                      },
                    ),
                  ),
                  TextButton(
                    onPressed: () => setState(() => _olvido = true),
                    child: const Text('¿Olvidaste tu PIN?'),
                  ),
                  const SizedBox(height: 12),
                ],
              ),
      ),
    );
  }
}

/// Puntos y teclado numérico. [onCompleto] devuelve un error para mostrar o
/// null si el PIN se aceptó.
class TecladoPin extends StatefulWidget {
  final String titulo;
  final Future<String?> Function(String pin) onCompleto;

  /// Aviso que se muestra desde el inicio.
  final String? error;

  /// Es la pantalla que tapa Kipu.
  final bool bloqueo;
  const TecladoPin({
    super.key,
    required this.titulo,
    required this.onCompleto,
    this.error,
    this.bloqueo = false,
  });

  @override
  State<TecladoPin> createState() => _TecladoPinState();
}

class _TecladoPinState extends State<TecladoPin> {
  static const _largo = 4;
  String _pin = '';
  late String? _error = widget.error;
  bool _ocupado = false;

  @override
  void initState() {
    super.initState();
    HardwareKeyboard.instance.addHandler(_teclado);
    // Que un campo que quedó abierto detrás no reciba los números.
    if (widget.bloqueo) FocusManager.instance.primaryFocus?.unfocus();
  }

  @override
  void dispose() {
    HardwareKeyboard.instance.removeHandler(_teclado);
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
  }

  @override
  Widget build(BuildContext context) {
    Widget tecla(String t) => Padding(
      padding: const EdgeInsets.all(8),
      child: SizedBox(
        width: 72,
        height: 72,
        child: Material(
          color: t.isEmpty ? Colors.transparent : Colors.white,
          shape: const CircleBorder(),
          child: t.isEmpty
              ? null
              : InkWell(
                  customBorder: const CircleBorder(),
                  onTap: () => _tecla(t),
                  child: Center(
                    child: t == '<'
                        ? Semantics(
                            // Sin Tooltip: el bloqueo está fuera del Navigator.
                            label: 'Borrar',
                            child: const KipuIcon(
                              KipuIcono.deshacer,
                              color: KipuColores.tinta,
                            ),
                          )
                        : Text(
                            t,
                            style: const TextStyle(
                              fontSize: 26,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                  ),
                ),
        ),
      ),
    );
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Cuadrito(KipuIcono.candado, const Color(0xFF12A58C), tam: 60),
            const SizedBox(height: 14),
            Text(
              widget.titulo,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 18),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (var i = 0; i < _largo; i++)
                  Container(
                    width: 16,
                    height: 16,
                    margin: const EdgeInsets.symmetric(horizontal: 8),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: i < _pin.length
                          ? KipuColores.morado
                          : Colors.transparent,
                      border: Border.all(color: KipuColores.morado, width: 2),
                    ),
                  ),
              ],
            ),
            SizedBox(
              height: 30,
              child: Center(
                child: Text(
                  _error ?? '',
                  style: const TextStyle(color: Color(0xFFD0384E)),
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
          ],
        ),
      ),
    );
  }
}
