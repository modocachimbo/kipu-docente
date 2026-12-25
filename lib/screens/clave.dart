import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../data/cuenta.dart';
import '../data/legal.dart' show correoContacto;
import '../main.dart' show db;
import '../theme.dart';
import '../widgets/cuadrito.dart';
import '../widgets/fondo_kipu.dart';
import '../widgets/kipu_icono.dart';
import '../widgets/ventana.dart';

const _naranja = Color(0xFFFF9500);

/// Contraseña olvidada: responde tu pregunta y pon una nueva. Si no hay
/// pregunta guardada, explica cómo entrar.
Future<void> recuperarClave(
  BuildContext context, {
  required String correo,
  required bool hayGoogle,
}) async {
  final cuenta = await db.leerCuenta();
  if (!context.mounted) return;
  final suya =
      cuenta != null &&
      cuenta.proveedor != 'demo' &&
      (correo.trim().isEmpty || cuenta.correo == normalizarCorreo(correo));
  if (suya && cuenta.tieneClave && cuenta.tienePregunta) {
    return showDialog<void>(
      context: context,
      builder: (_) => _VentanaClave(cuenta: cuenta, olvidada: true),
    );
  }
  final String texto;
  if (!suya) {
    texto =
        'En este equipo no hay ninguna cuenta con ese correo. Revisa cómo lo '
        'escribiste o crea tu cuenta.';
  } else if (hayGoogle) {
    texto =
        'Entra con el botón de Google usando ${cuenta.correo}. Tus datos se '
        'mantienen, y después puedes poner una contraseña nueva en Mi perfil.';
  } else {
    texto =
        'Esta cuenta no tiene una pregunta guardada para recuperar la '
        'contraseña. Escríbenos a $correoContacto y te ayudamos. Tus datos '
        'siguen en este equipo.';
  }
  await showDialog<void>(
    context: context,
    builder: (ctx) => DialogoKipu(
      icono: KipuIcono.llave,
      color: _naranja,
      titulo: '¿Olvidaste tu contraseña?',
      contenido: Text(texto),
      acciones: [
        FilledButton(
          onPressed: () => Navigator.pop(ctx),
          child: const Text('Entendido'),
        ),
      ],
    ),
  );
}

/// Cambiar la contraseña desde Mi perfil.
Future<void> cambiarClave(BuildContext context) async {
  final cuenta = await db.leerCuenta();
  if (cuenta == null || !context.mounted) return;
  await showDialog<void>(
    context: context,
    builder: (_) => _VentanaClave(cuenta: cuenta, olvidada: false),
  );
}

/// Cambiar la pregunta de recuperación desde Mi perfil.
Future<void> cambiarPregunta(BuildContext context) async {
  final cuenta = await db.leerCuenta();
  if (cuenta == null || !context.mounted) return;
  await showDialog<void>(
    context: context,
    builder: (ctx) => DialogoKipu(
      icono: KipuIcono.ayuda,
      color: _naranja,
      titulo: 'Pregunta de recuperación',
      subtitulo: 'Para cuando olvides tu contraseña',
      contenido: FormularioPregunta(
        inicial: cuenta.pregunta,
        alGuardar: () => Navigator.pop(ctx),
      ),
    ),
  );
}

class _VentanaClave extends StatefulWidget {
  final Cuenta cuenta;

  /// true: responde la pregunta. false: escribe la contraseña actual.
  final bool olvidada;
  const _VentanaClave({required this.cuenta, required this.olvidada});

  @override
  State<_VentanaClave> createState() => _VentanaClaveState();
}

class _VentanaClaveState extends State<_VentanaClave> {
  final _form = GlobalKey<FormState>();
  final _prueba = TextEditingController();
  final _nueva = TextEditingController();
  bool _ver = false;
  bool _ocupado = false;
  String? _error;

  bool get _pidePrueba => widget.olvidada || db.pideClaveActual(widget.cuenta);

  @override
  void dispose() {
    _prueba.dispose();
    _nueva.dispose();
    super.dispose();
  }

  Future<void> _guardar() async {
    if (_ocupado || !_form.currentState!.validate()) return;
    setState(() => _ocupado = true);
    final avisos = ScaffoldMessenger.of(context);
    final error = widget.olvidada
        ? await db.recuperarClave(respuesta: _prueba.text, nueva: _nueva.text)
        : await db.cambiarClave(actual: _prueba.text, nueva: _nueva.text);
    if (!mounted) return;
    if (error != null) {
      setState(() {
        _ocupado = false;
        _error = error;
      });
      return;
    }
    Navigator.pop(context);
    avisos.showSnackBar(
      const SnackBar(content: Text('Tu contraseña nueva ya está guardada')),
    );
  }

  @override
  Widget build(BuildContext context) => DialogoKipu(
    icono: KipuIcono.llave,
    color: _naranja,
    titulo: widget.olvidada
        ? '¿Olvidaste tu contraseña?'
        : 'Cambiar contraseña',
    subtitulo: widget.cuenta.correo,
    contenido: Form(
      key: _form,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (widget.olvidada) ...[
            Text(
              widget.cuenta.pregunta!,
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 10),
          ] else
            const SizedBox(height: 6),
          if (_pidePrueba) ...[
            TextFormField(
              controller: _prueba,
              autofocus: true,
              obscureText: !widget.olvidada && !_ver,
              textInputAction: TextInputAction.next,
              decoration: InputDecoration(
                labelText: widget.olvidada
                    ? 'Tu respuesta'
                    : 'Contraseña actual',
              ),
              validator: (v) => (v ?? '').trim().isEmpty
                  ? widget.olvidada
                        ? 'Escribe tu respuesta'
                        : 'Escribe tu contraseña actual'
                  : null,
            ),
            const SizedBox(height: 12),
          ],
          TextFormField(
            controller: _nueva,
            obscureText: !_ver,
            onFieldSubmitted: (_) => _guardar(),
            decoration: InputDecoration(
              labelText: 'Contraseña nueva (mínimo 6)',
              suffixIcon: IconButton(
                tooltip: _ver ? 'Ocultar' : 'Mostrar',
                icon: KipuIcon(
                  _ver ? KipuIcono.ojoCerrado : KipuIcono.ojo,
                  size: 20,
                  color: KipuColores.gris,
                ),
                onPressed: () => setState(() => _ver = !_ver),
              ),
            ),
            validator: (v) => (v ?? '').length < 6
                ? 'La contraseña debe tener al menos 6 caracteres'
                : null,
          ),
          if (_error != null) AvisoError(_error!),
        ],
      ),
    ),
    acciones: [
      OutlinedButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancelar'),
      ),
      FilledButton(
        onPressed: _ocupado ? null : _guardar,
        child: const Text('Guardar'),
      ),
    ],
  );
}

/// Elegir la pregunta y escribir la respuesta.
class FormularioPregunta extends StatefulWidget {
  final String? inicial;
  final VoidCallback? alGuardar;
  const FormularioPregunta({super.key, this.inicial, this.alGuardar});

  @override
  State<FormularioPregunta> createState() => _FormularioPreguntaState();
}

class _FormularioPreguntaState extends State<FormularioPregunta> {
  final _form = GlobalKey<FormState>();
  late final _pregunta = TextEditingController(
    text: widget.inicial ?? preguntasClave.first,
  );
  final _respuesta = TextEditingController();

  @override
  void dispose() {
    _pregunta.dispose();
    _respuesta.dispose();
    super.dispose();
  }

  Future<void> _elegir() async {
    final p = await elegirOpcion<String>(
      context,
      icono: KipuIcono.ayuda,
      color: _naranja,
      titulo: 'Elige una pregunta',
      actual: _pregunta.text,
      opciones: [for (final p in preguntasClave) (p, p)],
    );
    if (p != null) _pregunta.text = p;
  }

  Future<void> _guardar() async {
    if (!_form.currentState!.validate()) return;
    await db.guardarPregunta(_pregunta.text, _respuesta.text);
    if (mounted) widget.alGuardar?.call();
  }

  @override
  Widget build(BuildContext context) => Form(
    key: _form,
    child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 6),
        TextFormField(
          controller: _pregunta,
          readOnly: true,
          maxLines: null,
          onTap: _elegir,
          decoration: const InputDecoration(
            labelText: 'Pregunta',
            suffixIcon: SizedBox(
              width: 44,
              child: Center(
                child: KipuIcon(
                  KipuIcono.abajo,
                  size: 18,
                  color: KipuColores.gris,
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 12),
        TextFormField(
          controller: _respuesta,
          onFieldSubmitted: (_) => _guardar(),
          decoration: const InputDecoration(
            labelText: 'Tu respuesta',
            helperText: 'No importan las mayúsculas ni las tildes.',
          ),
          validator: (v) => normalizarRespuesta(v ?? '').length < 3
              ? 'Escribe una respuesta de al menos 3 letras'
              : null,
        ),
        const SizedBox(height: 18),
        FilledButton(onPressed: _guardar, child: const Text('Guardar')),
        const SizedBox(height: 4),
      ],
    ),
  );
}

/// Se muestra una sola vez a las cuentas con contraseña que aún no tienen
/// pregunta: sin ella no habría forma segura de poner una contraseña nueva.
class ProtegerCuenta extends StatelessWidget {
  const ProtegerCuenta({super.key});

  static const _titulo = 'Protege tu cuenta';
  static const _texto =
      'Elige una pregunta que solo tú sepas responder. Te servirá para poner '
      'una contraseña nueva si olvidas la tuya.';

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: KipuColores.moradoOscuro,
    body: AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Stack(
        children: [
          const Positioned.fill(child: FondoKipu()),
          Positioned.fill(
            child: LayoutBuilder(
              builder: (context, c) => c.maxWidth >= 900
                  ? const Center(
                      child: SingleChildScrollView(
                        padding: EdgeInsets.all(24),
                        child: Column(
                          children: [
                            LogoBlanco(alto: 44),
                            SizedBox(height: 22),
                            TarjetaSobreFondo(
                              ancho: 460,
                              margen: EdgeInsets.fromLTRB(30, 28, 30, 24),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  Row(
                                    children: [
                                      Cuadrito(
                                        KipuIcono.candado,
                                        _naranja,
                                        tam: 44,
                                      ),
                                      SizedBox(width: 14),
                                      Text(
                                        _titulo,
                                        style: TextStyle(
                                          fontSize: 24,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ],
                                  ),
                                  SizedBox(height: 12),
                                  Text(
                                    _texto,
                                    style: TextStyle(
                                      color: KipuColores.gris,
                                      height: 1.4,
                                    ),
                                  ),
                                  SizedBox(height: 14),
                                  FormularioPregunta(),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    )
                  : const HojaSobreFondo(
                      cabecera: Padding(
                        padding: EdgeInsets.fromLTRB(24, 18, 24, 22),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            LogoBlanco(alto: 36),
                            SizedBox(height: 20),
                            Text(
                              _titulo,
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 26,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            SizedBox(height: 4),
                            Text(
                              _texto,
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 14,
                                height: 1.4,
                              ),
                            ),
                          ],
                        ),
                      ),
                      child: FormularioPregunta(),
                    ),
            ),
          ),
        ],
      ),
    ),
  );
}
