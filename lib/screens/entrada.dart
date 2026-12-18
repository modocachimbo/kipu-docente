import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../data/cuenta.dart';
import '../data/demo.dart';
import '../data/inicio_facebook.dart';
import '../data/inicio_google.dart';
import '../data/legal.dart';
import '../main.dart';
import '../theme.dart';
import '../widgets/boton_google.dart';
import '../widgets/kipu_icono.dart';
import 'cuenta.dart';
import 'cursos.dart' show confirmar;

/// Primera pantalla al abrir Kipu: crear cuenta o iniciar sesión. Sin cuenta
/// no se ve nada de la app.
class Entrada extends StatelessWidget {
  const Entrada({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: LayoutBuilder(
        builder: (context, c) {
          if (c.maxWidth >= 900) {
            return Row(
              children: [
                const SizedBox(width: 440, child: _PanelMorado()),
                Expanded(
                  child: Center(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.all(40),
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 460),
                        child: Container(
                          padding: const EdgeInsets.fromLTRB(32, 30, 32, 28),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(24),
                            border: Border.all(color: KipuColores.moradoClaro),
                            boxShadow: [
                              BoxShadow(
                                color: KipuColores.morado.withValues(
                                  alpha: .08,
                                ),
                                blurRadius: 30,
                                offset: const Offset(0, 12),
                              ),
                            ],
                          ),
                          child: const _Formulario(conTitulo: true),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            );
          }
          return SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(22, 18, 22, 28),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 440),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const _Logo(centrado: true, alto: 46),
                      const SizedBox(height: 12),
                      const SizedBox(height: 96, child: _Personajes()),
                      const SizedBox(height: 10),
                      const Text(
                        'Tu enseñanza, bien organizada',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 16),
                      const _Formulario(),
                    ],
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _Beneficio extends StatelessWidget {
  final KipuIcono icono;
  final String texto;
  const _Beneficio(this.icono, this.texto);

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: Row(
      children: [
        Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: .16),
            borderRadius: BorderRadius.circular(11),
          ),
          child: Center(child: KipuIcon(icono, size: 20, color: Colors.white)),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            texto,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 15,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    ),
  );
}

class _PanelMorado extends StatelessWidget {
  const _PanelMorado();

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            KipuColores.morado,
            Color.lerp(KipuColores.morado, Colors.white, .25)!,
          ],
        ),
      ),
      padding: const EdgeInsets.fromLTRB(36, 36, 36, 0),
      child: const Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _Logo(claro: true),
          SizedBox(height: 40),
          Text(
            'Tu enseñanza,\nbien organizada',
            style: TextStyle(
              color: Colors.white,
              fontSize: 32,
              height: 1.15,
              fontWeight: FontWeight.w700,
            ),
          ),
          SizedBox(height: 10),
          Text(
            'Cursos, asistencia, notas, horario y planificación.',
            style: TextStyle(color: Colors.white70, fontSize: 15),
          ),
          SizedBox(height: 28),
          _Beneficio(KipuIcono.asistencia, 'Pasa lista en segundos'),
          _Beneficio(
            KipuIcono.notas,
            'Registro de notas con promedios automáticos',
          ),
          _Beneficio(
            KipuIcono.planificacion,
            'Planifica tu año, unidades y sesiones',
          ),
          Spacer(),
          Flexible(flex: 0, child: SizedBox(height: 280, child: _Personajes())),
        ],
      ),
    );
  }
}

/// La profesora y el profesor juntos.
class _Personajes extends StatelessWidget {
  const _Personajes();

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Flexible(
          child: FractionallySizedBox(
            heightFactor: .96,
            child: Image.asset('assets/img/profesora.png'),
          ),
        ),
        Flexible(child: Image.asset('assets/img/profesor.png')),
      ],
    );
  }
}

/// Logo de Kipu Docente (assets/logo). En fondos de color va en blanco.
class _Logo extends StatelessWidget {
  final bool claro;
  final bool centrado;
  final double alto;
  const _Logo({this.claro = false, this.centrado = false, this.alto = 52});

  @override
  Widget build(BuildContext context) => Align(
    alignment: centrado ? Alignment.center : Alignment.centerLeft,
    child: SvgPicture.asset(
      claro
          ? 'assets/logo/kipu-logo-horizontal-blanco.svg'
          : 'assets/logo/kipu-logo-horizontal.svg',
      height: alto,
      semanticsLabel: 'Kipu Docente',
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
          SegmentedButton<bool>(
            showSelectedIcon: false,
            segments: const [
              ButtonSegment(value: true, label: Text('Crear cuenta')),
              ButtonSegment(value: false, label: Text('Iniciar sesión')),
            ],
            selected: {_crear},
            onSelectionChanged: (s) => setState(() {
              _crear = s.first;
              _error = null;
            }),
          ),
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
            decoration: const InputDecoration(labelText: 'Correo'),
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
              suffixIcon: IconButton(
                tooltip: _verClave ? 'Ocultar' : 'Mostrar',
                icon: Icon(
                  _verClave ? Icons.visibility_off : Icons.visibility,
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
                onPressed: () => showDialog(
                  context: context,
                  builder: (ctx) => AlertDialog(
                    title: const Text('¿Olvidaste tu contraseña?'),
                    content: const Text(
                      'Tu cuenta se guarda solo en este equipo. Para poner una '
                      'contraseña nueva, toca «Crear cuenta» y escribe el '
                      'mismo correo: tus datos se mantienen.',
                    ),
                    actions: [
                      FilledButton(
                        onPressed: () => Navigator.pop(ctx),
                        child: const Text('Entendido'),
                      ),
                    ],
                  ),
                ),
                child: const Text('¿Olvidaste tu contraseña?'),
              ),
            ),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 8, top: 4),
              child: Text(
                _error!,
                style: const TextStyle(
                  color: Color(0xFFD0384E),
                  fontSize: 13.5,
                ),
              ),
            ),
          const SizedBox(height: 6),
          FilledButton(
            onPressed: _ocupado ? null : _enviar,
            child: Text(_crear ? 'Crear cuenta' : 'Iniciar sesión'),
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
          const _Separador('¿Solo quieres mirar?'),
          OutlinedButton(
            onPressed: _ocupado ? null : _prueba,
            child: const Text('Entrar con la cuenta de prueba'),
          ),
          const SizedBox(height: 4),
          const Text(
            'Ya viene con colegios, cursos y notas de ejemplo.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 12.5, color: KipuColores.gris),
          ),
        ],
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
