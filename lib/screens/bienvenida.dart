import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:intl/intl.dart';

import '../data/cuenta.dart';
import '../main.dart';
import '../theme.dart';

/// Último paso al crear la cuenta: los datos del docente. El personaje
/// (profesora o profesor) se elige solo según el sexo.
class CompletarPerfil extends StatelessWidget {
  const CompletarPerfil({super.key});

  @override
  Widget build(BuildContext context) {
    // En celular el fondo es blanco, como en Telegram; en PC la tarjeta
    // blanca va sobre el fondo de Kipu.
    final pc = MediaQuery.sizeOf(context).width >= 900;
    return Scaffold(
      backgroundColor: pc ? KipuColores.fondo : Colors.white,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, c) {
            final ancho = c.maxWidth >= 900;
            final contenido = Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    SvgPicture.asset(
                      'assets/logo/kipu-logo-horizontal.svg',
                      height: ancho ? 40 : 34,
                      semanticsLabel: 'Kipu Docente',
                    ),
                    const Spacer(),
                    const _Paso(),
                  ],
                ),
                SizedBox(height: ancho ? 22 : 18),
                FormularioPerfil(
                  titulo: 'Completa tu perfil',
                  subtitulo:
                      'Así Kipu sabrá cómo saludarte. Puedes cambiarlo '
                      'después en Mi perfil.',
                  boton: 'Entrar a Kipu',
                  dosColumnas: ancho,
                ),
                const SizedBox(height: 6),
                Center(
                  child: TextButton(
                    onPressed: db.cerrarSesion,
                    child: const Text('Salir y entrar con otra cuenta'),
                  ),
                ),
              ],
            );
            return Center(
              child: SingleChildScrollView(
                padding: EdgeInsets.all(ancho ? 32 : 20),
                child: ConstrainedBox(
                  constraints: BoxConstraints(maxWidth: ancho ? 940 : 480),
                  child: ancho
                      ? Container(
                          padding: const EdgeInsets.fromLTRB(36, 30, 36, 20),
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
                          child: contenido,
                        )
                      : contenido,
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

/// «Paso 2 de 2»: el primero fue crear la cuenta.
class _Paso extends StatelessWidget {
  const _Paso();

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
    decoration: BoxDecoration(
      color: KipuColores.moradoClaro,
      borderRadius: BorderRadius.circular(99),
    ),
    child: Text(
      'Paso 2 de 2',
      style: TextStyle(
        fontSize: 13,
        fontWeight: FontWeight.w600,
        color: KipuColores.moradoOscuro,
      ),
    ),
  );
}

/// Editar los datos desde Mi perfil.
class EditarPerfil extends StatelessWidget {
  const EditarPerfil({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Editar mis datos')),
      body: Align(
        alignment: Alignment.topCenter,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(22, 4, 22, 32),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: FormularioPerfil(
              boton: 'Guardar',
              alGuardar: () => Navigator.pop(context),
            ),
          ),
        ),
      ),
    );
  }
}

class FormularioPerfil extends StatefulWidget {
  final String? titulo;
  final String? subtitulo;
  final String boton;
  final VoidCallback? alGuardar;

  /// En pantallas anchas la vista previa va a la izquierda y los datos a
  /// la derecha.
  final bool dosColumnas;

  const FormularioPerfil({
    super.key,
    required this.boton,
    this.titulo,
    this.subtitulo,
    this.alGuardar,
    this.dosColumnas = false,
  });

  @override
  State<FormularioPerfil> createState() => _FormularioPerfilState();
}

class _FormularioPerfilState extends State<FormularioPerfil> {
  final _form = GlobalKey<FormState>();
  final _nombre = TextEditingController();
  final _lugar = TextEditingController();
  final _celular = TextEditingController();
  final _cumpleTexto = TextEditingController();
  String? _genero;
  DateTime? _cumple;
  bool _faltaSexo = false;

  @override
  void initState() {
    super.initState();
    _cargar();
  }

  Future<void> _cargar() async {
    final nombre = await db.leerAjuste('nombre');
    final cuenta = await db.leerCuenta();
    final genero = await db.leerAjuste('genero');
    final cumple = await db.leerAjuste('cumple');
    _nombre.text = (nombre?.isNotEmpty ?? false)
        ? nombre!
        : (cuenta?.nombre ?? '');
    _lugar.text = await db.leerAjuste('lugar') ?? '';
    _celular.text = await db.leerAjuste('celular') ?? '';
    if (!mounted) return;
    setState(() {
      // En un perfil nuevo no se marca ningún sexo hasta que el docente elija.
      _genero = nombre == null ? null : (genero ?? 'profesor');
      _cumple = DateTime.tryParse(cumple ?? '');
      _cumpleTexto.text = _textoCumple;
    });
  }

  Future<void> _elegirCumple() async {
    final d = await showDatePicker(
      context: context,
      initialDate: _cumple ?? DateTime(1990, 1, 1),
      firstDate: DateTime(1940),
      lastDate: DateTime.now(),
      initialEntryMode: DatePickerEntryMode.input,
      helpText: 'Tu cumpleaños',
    );
    if (d != null) {
      setState(() {
        _cumple = d;
        _cumpleTexto.text = _textoCumple;
      });
    }
  }

  String get _textoCumple =>
      _cumple == null ? '' : DateFormat('dd/MM/yyyy').format(_cumple!);

  @override
  void dispose() {
    _nombre.dispose();
    _lugar.dispose();
    _celular.dispose();
    _cumpleTexto.dispose();
    super.dispose();
  }

  Future<void> _guardar() async {
    final ok = _form.currentState!.validate();
    setState(() => _faltaSexo = _genero == null);
    if (!ok || _genero == null) return;
    await db.guardarPerfil(
      nombre: _nombre.text,
      genero: _genero!,
      lugar: _lugar.text,
      cumple: _cumple,
      celular: _celular.text,
    );
    widget.alGuardar?.call();
  }

  String get _saludo {
    final primerNombre = _nombre.text.trim().split(' ').first;
    final nombre = primerNombre.isEmpty ? '' : ' $primerNombre';
    if (_genero == null) return '¡Hola${nombre.isEmpty ? '' : ',$nombre'}!';
    return '¡Hola, ${_genero == 'profesora' ? 'Profesora' : 'Profesor'}$nombre!';
  }

  void _elegir(String g) => setState(() {
    _genero = g;
    _faltaSexo = false;
  });

  /// Arriba, como en Telegram: los dos avatares para elegir y el saludo,
  /// que cambia solo.
  Widget _vistaPrevia({required bool grande}) {
    final tam = grande ? 112.0 : 92.0;
    return Column(
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            _Avatar(
              imagen: 'assets/img/profesora.png',
              texto: 'Profesora',
              tam: tam,
              elegido: _genero == 'profesora',
              apagado: _genero == 'profesor',
              onTap: () => _elegir('profesora'),
            ),
            SizedBox(width: grande ? 28 : 24),
            _Avatar(
              imagen: 'assets/img/profesor.png',
              texto: 'Profesor',
              tam: tam,
              elegido: _genero == 'profesor',
              apagado: _genero == 'profesora',
              onTap: () => _elegir('profesor'),
            ),
          ],
        ),
        const SizedBox(height: 16),
        // Al elegir Profesora o Profesor el saludo entra con un fundido.
        AnimatedSwitcher(
          duration: const Duration(milliseconds: 260),
          transitionBuilder: (child, a) => FadeTransition(
            opacity: a,
            child: SlideTransition(
              position: Tween(
                begin: const Offset(0, .25),
                end: Offset.zero,
              ).animate(a),
              child: child,
            ),
          ),
          child: Text(
            _saludo,
            key: ValueKey(_genero),
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: grande ? 22 : 20,
              fontWeight: FontWeight.w700,
              color: KipuColores.tinta,
            ),
          ),
        ),
        const SizedBox(height: 2),
        Text(
          _faltaSexo
              ? 'Toca Profesora o Profesor para seguir'
              : _genero == null
              ? 'Toca cómo quieres que te salude Kipu'
              : 'Así te saludará Kipu',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 13.5,
            color: _faltaSexo ? const Color(0xFFD0384E) : KipuColores.gris,
            fontWeight: _faltaSexo ? FontWeight.w600 : FontWeight.w400,
          ),
        ),
      ],
    );
  }

  Widget _campos() => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      _Grupo([
        _Fila(
          icono: Icons.person_outline,
          child: TextFormField(
            controller: _nombre,
            textCapitalization: TextCapitalization.words,
            onChanged: (_) => setState(() {}),
            decoration: _sinBorde(
              'Nombres y apellidos',
              'Ej. Lucía Ramos Flores',
            ),
            validator: (v) =>
                (v == null || v.trim().isEmpty) ? 'Escribe tu nombre' : null,
          ),
        ),
      ]),
      const _Titulo('OPCIONAL'),
      _Grupo([
        _Fila(
          icono: Icons.cake_outlined,
          child: TextFormField(
            controller: _cumpleTexto,
            readOnly: true,
            onTap: _elegirCumple,
            decoration: _sinBorde('Cumpleaños', 'Elegir fecha'),
          ),
        ),
        _Fila(
          icono: Icons.phone_outlined,
          child: TextFormField(
            controller: _celular,
            keyboardType: TextInputType.phone,
            decoration: _sinBorde('Celular', 'Ej. 987 654 321'),
          ),
        ),
        _Fila(
          icono: Icons.location_on_outlined,
          child: TextFormField(
            controller: _lugar,
            textCapitalization: TextCapitalization.words,
            decoration: _sinBorde('Ciudad', 'Ej. Huacho, Perú'),
          ),
        ),
      ]),
      const SizedBox(height: 22),
      FilledButton(onPressed: _guardar, child: Text(widget.boton)),
    ],
  );

  InputDecoration _sinBorde(String etiqueta, String ejemplo) => InputDecoration(
    labelText: etiqueta,
    hintText: ejemplo,
    filled: false,
    border: InputBorder.none,
    enabledBorder: InputBorder.none,
    focusedBorder: InputBorder.none,
    errorBorder: InputBorder.none,
    focusedErrorBorder: InputBorder.none,
    contentPadding: const EdgeInsets.symmetric(vertical: 12),
  );

  @override
  Widget build(BuildContext context) {
    final cabecera = [
      if (widget.titulo != null) ...[
        Text(
          widget.titulo!,
          style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 4),
        Text(
          widget.subtitulo ?? '',
          style: const TextStyle(color: KipuColores.gris, fontSize: 14),
        ),
        const SizedBox(height: 18),
      ],
    ];
    return Form(
      key: _form,
      child: widget.dosColumnas
          ? Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: 300,
                  child: Padding(
                    padding: const EdgeInsets.only(top: 70),
                    child: _vistaPrevia(grande: true),
                  ),
                ),
                Container(
                  width: 1,
                  height: 440,
                  margin: const EdgeInsets.symmetric(horizontal: 32),
                  color: const Color(0xFFECEBF3),
                ),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [...cabecera, _campos()],
                  ),
                ),
              ],
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                ...cabecera,
                _vistaPrevia(grande: false),
                const SizedBox(height: 22),
                _campos(),
              ],
            ),
    );
  }
}

/// Avatar redondo para elegir Profesora o Profesor.
class _Avatar extends StatelessWidget {
  final String imagen;
  final String texto;
  final double tam;
  final bool elegido;
  final bool apagado;
  final VoidCallback onTap;

  const _Avatar({
    required this.imagen,
    required this.texto,
    required this.tam,
    required this.elegido,
    required this.apagado,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: elegido,
      label: texto,
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedOpacity(
          duration: const Duration(milliseconds: 160),
          opacity: apagado ? .45 : 1,
          child: Column(
            children: [
              // El elegido crece un poco con un pequeño rebote.
              AnimatedScale(
                scale: elegido ? 1.06 : 1,
                duration: const Duration(milliseconds: 280),
                curve: Curves.easeOutBack,
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    AnimatedContainer(
                      duration: const Duration(milliseconds: 160),
                      width: tam,
                      height: tam,
                      padding: const EdgeInsets.all(3),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: elegido
                              ? KipuColores.morado
                              : const Color(0xFFE2E1EC),
                          width: elegido ? 3 : 1.5,
                        ),
                      ),
                      child: Container(
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: KipuColores.moradoClaro,
                        ),
                        clipBehavior: Clip.antiAlias,
                        child: Transform.scale(
                          scale: 2.4,
                          alignment: const Alignment(0, -0.85),
                          child: Image.asset(imagen, fit: BoxFit.contain),
                        ),
                      ),
                    ),
                    Positioned(
                      right: 0,
                      bottom: 2,
                      child: AnimatedScale(
                        scale: elegido ? 1 : 0,
                        duration: const Duration(milliseconds: 240),
                        curve: Curves.easeOutBack,
                        child: Container(
                          padding: const EdgeInsets.all(3),
                          decoration: BoxDecoration(
                            color: KipuColores.morado,
                            shape: BoxShape.circle,
                            border: Border.all(color: Colors.white, width: 2),
                          ),
                          child: const Icon(
                            Icons.check,
                            size: 16,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              Text(
                texto,
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: elegido ? FontWeight.w700 : FontWeight.w600,
                  color: elegido ? KipuColores.moradoOscuro : KipuColores.tinta,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Encabezado chico de un grupo, como en los ajustes de Telegram.
class _Titulo extends StatelessWidget {
  final String texto;
  const _Titulo(this.texto);

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 18, 16, 6),
    child: Text(
      texto,
      style: const TextStyle(
        fontSize: 12.5,
        letterSpacing: .6,
        fontWeight: FontWeight.w600,
        color: KipuColores.gris,
      ),
    ),
  );
}

/// Grupo de filas con líneas finas entre ellas.
class _Grupo extends StatelessWidget {
  final List<Widget> filas;
  const _Grupo(this.filas);

  @override
  Widget build(BuildContext context) => Container(
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: const Color(0xFFE6E5EF)),
    ),
    child: Column(
      children: [
        for (var i = 0; i < filas.length; i++) ...[
          if (i > 0)
            const Divider(height: 1, indent: 56, color: Color(0xFFEDECF4)),
          filas[i],
        ],
      ],
    ),
  );
}

class _Fila extends StatelessWidget {
  final IconData icono;
  final Widget child;
  const _Fila({required this.icono, required this.child});

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 2, 16, 2),
    child: Row(
      children: [
        Icon(icono, color: KipuColores.morado, size: 22),
        const SizedBox(width: 18),
        Expanded(child: child),
      ],
    ),
  );
}
