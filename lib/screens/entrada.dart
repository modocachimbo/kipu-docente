import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../data/cuenta.dart';
import '../data/demo.dart';
import '../data/inicio_facebook.dart';
import '../data/inicio_google.dart';
import '../data/legal.dart';
import '../main.dart';
import '../theme.dart';
import '../widgets/boton_google.dart';
import '../widgets/cuadrito.dart';
import '../widgets/fondo_kipu.dart';
import '../widgets/kipu_icono.dart';
import '../widgets/ventana.dart';
import 'cuenta.dart';
import 'cursos.dart' show confirmar;

/// Primera pantalla al abrir Kipu: crear cuenta o iniciar sesión. Sin cuenta
/// no se ve nada de la app.
class Entrada extends StatelessWidget {
  const Entrada({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: KipuColores.moradoOscuro,
      body: AnnotatedRegion<SystemUiOverlayStyle>(
        value: SystemUiOverlayStyle.light,
        child: Stack(
          children: [
            const Positioned.fill(child: FondoKipu()),
            Positioned.fill(
              child: LayoutBuilder(
                builder: (context, c) => c.maxWidth >= 900
                    ? const Row(
                        children: [
                          Expanded(flex: 11, child: _Presentacion()),
                          Expanded(
                            flex: 9,
                            child: Center(
                              child: SingleChildScrollView(
                                padding: EdgeInsets.fromLTRB(12, 24, 40, 24),
                                child: TarjetaSobreFondo(
                                  ancho: 460,
                                  margen: EdgeInsets.fromLTRB(30, 28, 30, 24),
                                  child: _Formulario(conTitulo: true),
                                ),
                              ),
                            ),
                          ),
                        ],
                      )
                    : const HojaSobreFondo(
                        cabecera: _CabeceraCelular(),
                        child: _Formulario(),
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Celular: logo y frase a la izquierda, los docentes a la derecha.
class _CabeceraCelular extends StatelessWidget {
  const _CabeceraCelular();

  @override
  Widget build(BuildContext context) => const Padding(
    padding: EdgeInsets.fromLTRB(24, 18, 16, 0),
    child: SizedBox(
      height: 158,
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                LogoBlanco(alto: 38),
                SizedBox(height: 20),
                Text(
                  'Tu enseñanza,\nbien organizada',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 22,
                    height: 1.2,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
          SizedBox(width: 128, child: _Personajes()),
        ],
      ),
    ),
  );
}

/// Computadora: qué hace Kipu, con los docentes apoyados abajo.
class _Presentacion extends StatelessWidget {
  const _Presentacion();

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, c) => Stack(
      children: [
        Positioned(
          right: 12,
          bottom: 0,
          height: math.min(c.maxHeight * .56, c.maxWidth * .56),
          width: c.maxWidth * .46,
          child: const _Personajes(),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(56, 40, 24, 40),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const LogoBlanco(alto: 48),
              const Spacer(),
              const Text(
                'Tu enseñanza,\nbien organizada',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 42,
                  height: 1.12,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 28),
              for (final (icono, color, texto) in [
                (
                  KipuIcono.asistencia,
                  colorSeccion('Asistencia'),
                  'Pasa lista en segundos',
                ),
                (
                  KipuIcono.notas,
                  colorSeccion('Horario'),
                  'Notas con promedios\nautomáticos',
                ),
                (
                  KipuIcono.planificacion,
                  colorSeccion('Mi diario'),
                  'Planifica tu año,\nunidades y sesiones',
                ),
              ])
                Padding(
                  padding: const EdgeInsets.only(bottom: 14),
                  child: Row(
                    children: [
                      Cuadrito(icono, color, tam: 42),
                      const SizedBox(width: 14),
                      Text(
                        texto,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 16,
                          height: 1.25,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              const Spacer(),
            ],
          ),
        ),
      ],
    ),
  );
}

/// La profesora y el profesor juntos.
class _Personajes extends StatelessWidget {
  const _Personajes();

  @override
  Widget build(BuildContext context) => FittedBox(
    alignment: Alignment.bottomCenter,
    child: SizedBox(
      height: 400,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Image.asset('assets/img/profesora.png', height: 384),
          Image.asset('assets/img/profesor.png', height: 400),
        ],
      ),
    ),
  );
}

class _Formulario extends StatefulWidget {
  /// En la computadora el formulario lleva su propio título.
  final bool conTitulo;
  const _Formulario({this.conTitulo = false});

  @override
  State<_Formulario> createState() => _FormularioState();
}

class _FormularioState extends State<_Formulario> {
  bool _crear = true;
  bool _acepto = false;
  bool _verClave = false;
  bool _ocupado = false;
  String? _error;
  final _form = GlobalKey<FormState>();
  final _correo = TextEditingController();
  final _clave = TextEditingController();
  StreamSubscription<PerfilGoogle>? _googleWeb;

  bool get _hayGoogle => InicioGoogle.instancia.disponible;
  bool get _hayFacebook => InicioFacebook.instancia.disponible;
  bool get _haySocial => _hayGoogle || _hayFacebook;

  @override
  void initState() {
    super.initState();
    // En la web Google avisa cuando alguien usa su botón.
    if (_hayGoogle && InicioGoogle.instancia.conBotonPropio) {
      _googleWeb = InicioGoogle.instancia.entradas.listen(_entrarGoogle);
    }
    if (_hayFacebook) InicioFacebook.instancia.preparar().ignore();
    _reconocer();
  }

  /// Si en este equipo ya hay una cuenta con correo, empieza en «Iniciar
  /// sesión» con el correo puesto.
  Future<void> _reconocer() async {
    final cuenta = await db.leerCuenta();
    if (!mounted || cuenta == null || cuenta.proveedor == 'demo') return;
    if (_correo.text.isNotEmpty || _clave.text.isNotEmpty) return;
    setState(() {
      _crear = false;
      if (cuenta.proveedor == 'correo') _correo.text = cuenta.correo;
    });
  }

  void _cambiar(bool crear) => setState(() {
    _crear = crear;
    _error = null;
  });

  Future<void> _olvido() async {
    final crear = await ventanaCentrada<bool>(
      context: context,
      ancho: 420,
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const CabeceraVentana(
              KipuIcono.llave,
              Color(0xFFFF9500),
              '¿Olvidaste tu contraseña?',
              'Puedes poner una nueva',
            ),
            const SizedBox(height: 14),
            const Text(
              'Tu cuenta se guarda solo en este equipo. Escribe el mismo '
              'correo con una contraseña nueva: tus datos se mantienen.',
              style: TextStyle(fontSize: 14.5, height: 1.4),
            ),
            const SizedBox(height: 18),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Poner contraseña nueva'),
            ),
          ],
        ),
      ),
    );
    if (crear != true || !mounted) return;
    _clave.clear();
    _cambiar(true);
  }

  @override
  void dispose() {
    _googleWeb?.cancel();
    _correo.dispose();
    _clave.dispose();
    super.dispose();
  }

  Future<void> _google() async {
    setState(() {
      _error = null;
      _ocupado = true;
    });
    try {
      final p = await InicioGoogle.instancia.entrar();
      if (p != null) return await _entrarGoogle(p);
    } catch (e) {
      if (mounted) {
        setState(
          () => _error =
              'No se pudo entrar con Google. Revisa tu '
              'conexión a internet e inténtalo otra vez.',
        );
      }
    }
    if (mounted) setState(() => _ocupado = false);
  }

  Future<void> _facebook() async {
    setState(() {
      _error = null;
      _ocupado = true;
    });
    String? error;
    try {
      final p = await InicioFacebook.instancia.entrar();
      if (p != null && p.correo == null) {
        await InicioFacebook.instancia.salir();
        error =
            'Tu cuenta de Facebook no compartió un correo. Entra con '
            'Google o con tu correo.';
      } else if (p != null) {
        error = await db.entrarConProveedor(
          proveedor: 'facebook',
          correo: p.correo!,
          nombre: p.nombre,
        );
        if (error != null) await InicioFacebook.instancia.salir();
      }
    } catch (_) {
      error =
          'No se pudo entrar con Facebook. Revisa tu conexión a '
          'internet e inténtalo otra vez.';
    }
    if (mounted) {
      setState(() {
        _ocupado = false;
        _error = error;
      });
    }
  }

  Future<void> _entrarGoogle(PerfilGoogle p) async {
    final error = await db.entrarConProveedor(
      proveedor: 'google',
      correo: p.correo,
      nombre: p.nombre,
    );
    if (error != null) await InicioGoogle.instancia.salir();
    if (mounted) {
      setState(() {
        _ocupado = false;
        _error = error;
      });
    }
  }

  Future<void> _enviar() async {
    setState(() => _error = null);
    if (!_form.currentState!.validate()) return;
    if (_crear && !_acepto) {
      setState(
        () => _error =
            'Para crear tu cuenta acepta los Términos de uso y la '
            'Política de privacidad.',
      );
      return;
    }
    setState(() => _ocupado = true);
    final error = _crear
        ? await db.crearCuentaCorreo(correo: _correo.text, clave: _clave.text)
        : await db.iniciarSesionCorreo(_correo.text, _clave.text);
    if (mounted) {
      setState(() {
        _ocupado = false;
        _error = error;
      });
    }
  }

  Future<void> _prueba() async {
    // La cuenta de prueba reemplaza los datos de este equipo: si ya hay una
    // cuenta real aquí, se pide confirmar.
    final actual = await db.leerCuenta();
    if (!mounted) return;
    if (actual != null && actual.proveedor != 'demo') {
      final ok = await confirmar(
        context,
        '¿Entrar con la cuenta de prueba?',
        'En este equipo está la cuenta ${actual.correo}. La cuenta de prueba '
            'reemplazará sus colegios, cursos y notas por datos de ejemplo, y '
            'no hay forma de recuperarlos.',
        accion: 'Reemplazar',
      );
      if (!ok || !mounted) return;
    }
    setState(() => _ocupado = true);
    await db.entrarConCuentaDePrueba(() => cargarDatosDeEjemplo(db));
  }

  void _abrirLegal(DocumentoLegal d) => Navigator.push(
    context,
    MaterialPageRoute(builder: (_) => PantallaLegal(d)),
  );

  @override
  Widget build(BuildContext context) {
    final enlace = TextStyle(
      color: KipuColores.morado,
      fontWeight: FontWeight.w600,
    );
    final legal = <InlineSpan>[
      TextSpan(
        text: 'Términos de uso',
        style: enlace,
        recognizer: TapGestureRecognizer()
          ..onTap = () => _abrirLegal(terminosUso),
      ),
      const TextSpan(text: ' y la '),
      TextSpan(
        text: 'Política de privacidad',
        style: enlace,
        recognizer: TapGestureRecognizer()
          ..onTap = () => _abrirLegal(politicaPrivacidad),
      ),
    ];
    return Form(
      key: _form,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (widget.conTitulo) ...[
            Text(
              _crear ? 'Crea tu cuenta' : 'Ingresa a tu cuenta',
              style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 4),
            Text(
              _crear
                  ? 'Empieza a organizar tus clases en minutos.'
                  : 'Qué bueno verte de nuevo.',
              style: const TextStyle(fontSize: 14.5, color: KipuColores.gris),
            ),
            const SizedBox(height: 20),
          ],
          _Pestanas(crear: _crear, onCambio: _cambiar),
          const SizedBox(height: 16),
          if (_haySocial) ...[
            // Google y Facebook del mismo tamaño (el de Google llega a 400).
            Center(
              child: LayoutBuilder(
                builder: (context, c) {
                  final ancho = c.maxWidth.clamp(200.0, 400.0);
                  return SizedBox(
                    width: ancho,
                    child: Column(
                      children: [
                        if (_hayGoogle)
                          InicioGoogle.instancia.conBotonPropio
                              ? botonGoogleWeb(
                                  ancho,
                                  _BotonSocial(
                                    logo: const _LogoGoogle(),
                                    texto: 'Continuar con Google',
                                    onTap: () {},
                                  ),
                                )
                              : _BotonSocial(
                                  logo: const _LogoGoogle(),
                                  texto: 'Continuar con Google',
                                  onTap: _ocupado ? () {} : _google,
                                ),
                        if (_hayGoogle && _hayFacebook)
                          const SizedBox(height: 10),
                        if (_hayFacebook)
                          _BotonSocial(
                            logo: const _LogoFacebook(),
                            texto: 'Continuar con Facebook',
                            onTap: _ocupado ? () {} : _facebook,
                          ),
                      ],
                    ),
                  );
                },
              ),
            ),
            const _Separador('o con tu correo'),
          ],
          TextFormField(
            controller: _correo,
            keyboardType: TextInputType.emailAddress,
            autofillHints: const [AutofillHints.email],
            textInputAction: TextInputAction.next,
            decoration: const InputDecoration(
              labelText: 'Correo',
              prefixIcon: _IconoCampo(KipuIcono.correo),
            ),
            validator: (v) =>
                correoValido(v ?? '') ? null : 'Escribe un correo válido',
          ),
          const SizedBox(height: 10),
          TextFormField(
            controller: _clave,
            obscureText: !_verClave,
            autofillHints: [
              _crear ? AutofillHints.newPassword : AutofillHints.password,
            ],
            onFieldSubmitted: (_) => _enviar(),
            decoration: InputDecoration(
              labelText: _crear ? 'Contraseña (mínimo 6)' : 'Contraseña',
              prefixIcon: const _IconoCampo(KipuIcono.candado),
              suffixIcon: IconButton(
                tooltip: _verClave ? 'Ocultar' : 'Mostrar',
                icon: KipuIcon(
                  _verClave ? KipuIcono.ojoCerrado : KipuIcono.ojo,
                  size: 20,
                  color: KipuColores.gris,
                ),
                onPressed: () => setState(() => _verClave = !_verClave),
              ),
            ),
            validator: (v) => (v ?? '').length < 6
                ? 'La contraseña debe tener al menos 6 caracteres'
                : null,
          ),
          if (_crear) ...[
            const SizedBox(height: 8),
            InkWell(
              onTap: () => setState(() => _acepto = !_acepto),
              child: Row(
                children: [
                  Checkbox(
                    value: _acepto,
                    onChanged: (v) => setState(() => _acepto = v ?? false),
                  ),
                  Expanded(
                    child: Padding(
                      padding: EdgeInsets.zero,
                      child: Text.rich(
                        TextSpan(
                          style: const TextStyle(fontSize: 13.5, height: 1.4),
                          children: [
                            const TextSpan(text: 'Acepto los '),
                            ...legal,
                            const TextSpan(text: ' de Kipu'),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ] else
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                onPressed: _olvido,
                child: const Text('¿Olvidaste tu contraseña?'),
              ),
            ),
          if (_error != null) _AvisoError(_error!),
          const SizedBox(height: 6),
          FilledButton(
            onPressed: _ocupado ? null : _enviar,
            child: Text(
              _ocupado
                  ? 'Un momento…'
                  : _crear
                  ? 'Crear cuenta'
                  : 'Iniciar sesión',
            ),
          ),
          const SizedBox(height: 10),
          Text.rich(
            TextSpan(
              style: const TextStyle(fontSize: 12.5, color: KipuColores.gris),
              children: _crear
                  ? [
                      TextSpan(
                        text: cobrosActivos
                            ? 'Después eliges: probar $diasPrueba días gratis '
                                  'o comprar tu plan.'
                            : 'Kipu es gratis. Tus datos se guardan en este '
                                  'equipo.',
                      ),
                      if (_haySocial) ...[
                        TextSpan(
                          text:
                              ' Al continuar con ${[if (_hayGoogle) 'Google', if (_hayFacebook) 'Facebook'].join(' o ')} aceptas los ',
                        ),
                        ...legal,
                        const TextSpan(text: '.'),
                      ],
                    ]
                  : [
                      const TextSpan(text: 'Al iniciar sesión aceptas los '),
                      ...legal,
                      const TextSpan(text: '.'),
                    ],
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 16),
          _BotonPrueba(onTap: _ocupado ? null : _prueba),
        ],
      ),
    );
  }
}

/// «Crear cuenta» e «Iniciar sesión» en un solo bloque.
class _Pestanas extends StatelessWidget {
  final bool crear;
  final ValueChanged<bool> onCambio;
  const _Pestanas({required this.crear, required this.onCambio});

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(4),
    decoration: BoxDecoration(
      color: KipuColores.fondo,
      borderRadius: BorderRadius.circular(16),
    ),
    child: Row(
      children: [
        for (final (valor, texto, color) in [
          (true, 'Crear cuenta', KipuColores.morado),
          (false, 'Iniciar sesión', ColorAccion.agregar),
        ])
          Expanded(
            child: Semantics(
              button: true,
              selected: crear == valor,
              child: Material(
                color: crear == valor ? color : Colors.transparent,
                borderRadius: BorderRadius.circular(12),
                child: InkWell(
                  borderRadius: BorderRadius.circular(12),
                  onTap: () => onCambio(valor),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 11),
                    child: Text(
                      texto,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w600,
                        color: crear == valor ? Colors.white : KipuColores.gris,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    ),
  );
}

class _IconoCampo extends StatelessWidget {
  final KipuIcono icono;
  const _IconoCampo(this.icono);

  @override
  Widget build(BuildContext context) => SizedBox(
    width: 48,
    child: Center(child: KipuIcon(icono, size: 20, color: KipuColores.morado)),
  );
}

class _AvisoError extends StatelessWidget {
  final String texto;
  const _AvisoError(this.texto);

  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.only(top: 6, bottom: 6),
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
    decoration: BoxDecoration(
      color: const Color(0xFFFDECEF),
      borderRadius: BorderRadius.circular(12),
    ),
    child: Row(
      children: [
        const KipuIcon(KipuIcono.aviso, size: 20, color: Color(0xFFD0384E)),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            texto,
            style: const TextStyle(color: Color(0xFFB02A3E), fontSize: 13.5),
          ),
        ),
      ],
    ),
  );
}

/// Entrar a mirar con datos de ejemplo, sin crear cuenta.
class _BotonPrueba extends StatelessWidget {
  final VoidCallback? onTap;
  const _BotonPrueba({required this.onTap});

  @override
  Widget build(BuildContext context) {
    const color = Color(0xFFFF9500);
    return Material(
      color: Color.lerp(color, Colors.white, .88),
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: const Padding(
          padding: EdgeInsets.all(12),
          child: Row(
            children: [
              Cuadrito(KipuIcono.ojo, color, tam: 38),
              SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Entrar con la cuenta de prueba',
                      style: TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    Text(
                      'Con colegios, cursos y notas de ejemplo',
                      style: TextStyle(fontSize: 12.5, color: KipuColores.gris),
                    ),
                  ],
                ),
              ),
              KipuIcon(KipuIcono.derecha, size: 18, color: KipuColores.gris),
            ],
          ),
        ),
      ),
    );
  }
}

/// Botón con la misma forma que el oficial de Google: píldora de 40 de
/// alto, logo a la izquierda y texto centrado.
class _BotonSocial extends StatelessWidget {
  final Widget logo;
  final String texto;
  final VoidCallback onTap;

  const _BotonSocial({
    required this.logo,
    required this.texto,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 40,
      width: double.infinity,
      child: OutlinedButton(
        onPressed: onTap,
        style: OutlinedButton.styleFrom(
          foregroundColor: const Color(0xFF1F1F1F),
          backgroundColor: Colors.white,
          side: const BorderSide(color: Color(0xFFDADCE0)),
          shape: const StadiumBorder(),
          padding: const EdgeInsets.symmetric(horizontal: 12),
        ),
        child: Stack(
          alignment: Alignment.center,
          children: [
            Align(alignment: Alignment.centerLeft, child: logo),
            // Como el botón de Google: el texto se centra en el espacio que
            // queda a la derecha del logo.
            Padding(
              padding: const EdgeInsets.only(left: 24),
              child: Text(
                texto,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                  letterSpacing: .25,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _LogoGoogle extends StatelessWidget {
  const _LogoGoogle();

  /// La «G» de cuatro colores, igual a la del botón oficial.
  static const _svg =
      '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 48 48">'
      '<path fill="#EA4335" d="M24 9.5c3.54 0 6.71 1.22 9.21 3.6l6.85-6.85C35.9 2.38 30.47 0 24 0 14.62 0 6.51 5.38 2.56 13.22l7.98 6.19C12.43 13.72 17.74 9.5 24 9.5z"/>'
      '<path fill="#4285F4" d="M46.98 24.55c0-1.57-.15-3.09-.38-4.55H24v9.02h12.94c-.58 2.96-2.26 5.48-4.78 7.18l7.73 6c4.51-4.18 7.09-10.36 7.09-17.65z"/>'
      '<path fill="#FBBC05" d="M10.53 28.59c-.48-1.45-.76-2.99-.76-4.59s.27-3.14.76-4.59l-7.98-6.19C.92 16.46 0 20.12 0 24c0 3.88.92 7.54 2.56 10.78l7.97-6.19z"/>'
      '<path fill="#34A853" d="M24 48c6.48 0 11.93-2.13 15.89-5.81l-7.73-6c-2.15 1.45-4.92 2.3-8.16 2.3-6.26 0-11.57-4.22-13.47-9.91l-7.98 6.19C6.51 42.62 14.62 48 24 48z"/>'
      '</svg>';

  @override
  Widget build(BuildContext context) =>
      SvgPicture.string(_svg, width: 18, height: 18);
}

/// La «f» blanca en el círculo azul de Facebook.
class _LogoFacebook extends StatelessWidget {
  const _LogoFacebook();

  @override
  Widget build(BuildContext context) => Container(
    width: 20,
    height: 20,
    alignment: Alignment.bottomCenter,
    decoration: const BoxDecoration(
      color: Color(0xFF1877F2),
      shape: BoxShape.circle,
    ),
    child: const Text(
      'f',
      style: TextStyle(
        color: Colors.white,
        fontSize: 17,
        height: 1.05,
        fontWeight: FontWeight.w800,
      ),
    ),
  );
}

class _Separador extends StatelessWidget {
  final String texto;
  const _Separador(this.texto);

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 14),
    child: Row(
      children: [
        const Expanded(child: Divider()),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10),
          child: Text(
            texto,
            style: const TextStyle(fontSize: 13, color: KipuColores.gris),
          ),
        ),
        const Expanded(child: Divider()),
      ],
    ),
  );
}

// ------------------------------------------------------- Elegir cómo empezar

/// Justo después de crear la cuenta: probar 7 días gratis o comprar un plan.
class ElegirPlan extends StatelessWidget {
  const ElegirPlan({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(22),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text(
                    '¡Bienvenido a Kipu!',
                    style: TextStyle(fontSize: 26, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'Prueba Kipu completo o elige tu plan.',
                    style: TextStyle(color: KipuColores.gris, fontSize: 15),
                  ),
                  const SizedBox(height: 18),
                  Container(
                    padding: const EdgeInsets.all(18),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(18),
                      gradient: LinearGradient(
                        colors: [
                          KipuColores.morado,
                          Color.lerp(KipuColores.morado, Colors.white, .2)!,
                        ],
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const Text(
                          '$diasPrueba días gratis',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 19,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 4),
                        const Text(
                          'Todo Kipu, sin tarjeta. Tus datos no se borran '
                          'cuando termina.',
                          style: TextStyle(color: Colors.white70),
                        ),
                        const SizedBox(height: 14),
                        FilledButton(
                          style: FilledButton.styleFrom(
                            backgroundColor: Colors.white,
                            foregroundColor: KipuColores.morado,
                          ),
                          onPressed: () => db.empezarPlan('prueba'),
                          child: const Text('Probar 7 días gratis'),
                        ),
                      ],
                    ),
                  ),
                  const Padding(
                    padding: EdgeInsets.fromLTRB(0, 22, 0, 12),
                    child: Text(
                      'O COMPRA TU PLAN',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 13,
                        letterSpacing: 1,
                        fontWeight: FontWeight.w600,
                        color: KipuColores.gris,
                      ),
                    ),
                  ),
                  const SelectorPlanes(),
                  TextButton(
                    onPressed: () => pedirCerrarSesion(context),
                    child: const Text('Salir y usar otra cuenta'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
