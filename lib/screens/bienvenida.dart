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
    return Scaffold(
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
                  subtitulo: 'Así Kipu sabrá cómo saludarte. Puedes cambiarlo '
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
                                color: KipuColores.morado.withValues(alpha: .08),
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

  /// Vista previa: el personaje y el saludo cambian solos.
  Widget _vistaPrevia({required bool grande}) {
    final personajes = _genero == null
        ? ['assets/img/profesora.png', 'assets/img/profesor.png']
        : [
            _genero == 'profesora'
                ? 'assets/img/profesora.png'
                : 'assets/img/profesor.png',
          ];
    final figura = SizedBox(
      height: grande ? 250 : 120,
      width: (grande ? 120.0 : 56.0) * personajes.length,
      child: Row(
        children: [
          for (final p in personajes)
            Expanded(
              child: Image.asset(p, alignment: Alignment.bottomCenter),
            ),
        ],
      ),
    );
    final textos = [
      const Text(
        'Así te saludará Kipu',
        style: TextStyle(fontSize: 13, color: KipuColores.gris),
      ),
      const SizedBox(height: 2),
      Text(
        _saludo,
        textAlign: grande ? TextAlign.center : TextAlign.start,
        style: TextStyle(
          fontSize: grande ? 22 : 18,
          fontWeight: FontWeight.w700,
          color: KipuColores.tinta,
        ),
      ),
    ];
    return Container(
      padding: grande
          ? const EdgeInsets.fromLTRB(20, 28, 20, 24)
          : const EdgeInsets.fromLTRB(14, 12, 16, 12),
      decoration: BoxDecoration(
        color: KipuColores.moradoClaro.withValues(alpha: .55),
        borderRadius: BorderRadius.circular(20),
      ),
      child: grande
          ? Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [figura, const SizedBox(height: 18), ...textos],
            )
          : Row(
              children: [
                figura,
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: textos,
                  ),
                ),
              ],
            ),
    );
  }

  Widget _campos() => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      TextFormField(
        controller: _nombre,
        textCapitalization: TextCapitalization.words,
        onChanged: (_) => setState(() {}),
        decoration: const InputDecoration(
          labelText: 'Nombres y apellidos',
          hintText: 'Ej. Lucía Ramos Flores',
          prefixIcon: Icon(Icons.person_outline),
        ),
        validator: (v) =>
            (v == null || v.trim().isEmpty) ? 'Escribe tu nombre' : null,
      ),
      const SizedBox(height: 16),
      const Text(
        'Te saludaremos como',
        style: TextStyle(fontWeight: FontWeight.w600),
      ),
      const SizedBox(height: 8),
      Row(
        children: [
          _OpcionSexo(
            imagen: 'assets/img/profesora.png',
            texto: 'Profesora',
            elegido: _genero == 'profesora',
            onTap: () => setState(() {
              _genero = 'profesora';
              _faltaSexo = false;
            }),
          ),
          const SizedBox(width: 10),
          _OpcionSexo(
            imagen: 'assets/img/profesor.png',
            texto: 'Profesor',
            elegido: _genero == 'profesor',
            onTap: () => setState(() {
              _genero = 'profesor';
              _faltaSexo = false;
            }),
          ),
        ],
      ),
      if (_faltaSexo)
        const Padding(
          padding: EdgeInsets.only(top: 6, left: 12),
          child: Text(
            'Elige cómo quieres que te saludemos',
            style: TextStyle(color: Color(0xFFD0384E), fontSize: 12.5),
          ),
        ),
      const SizedBox(height: 16),
      LayoutBuilder(
        builder: (context, c) {
          final cumple = TextFormField(
            controller: _cumpleTexto,
            readOnly: true,
            onTap: _elegirCumple,
            decoration: const InputDecoration(
              labelText: 'Cumpleaños (opcional)',
              hintText: 'Elegir fecha',
              prefixIcon: Icon(Icons.cake_outlined),
            ),
          );
          final celular = TextFormField(
            controller: _celular,
            keyboardType: TextInputType.phone,
            decoration: const InputDecoration(
              labelText: 'Celular (opcional)',
              prefixIcon: Icon(Icons.phone_outlined),
            ),
          );
          // En celular van uno debajo del otro para que se lean completos.
          if (c.maxWidth < 460) {
            return Column(
              children: [cumple, const SizedBox(height: 16), celular],
            );
          }
          return Row(
            children: [
              Expanded(child: cumple),
              const SizedBox(width: 10),
              Expanded(child: celular),
            ],
          );
        },
      ),
      const SizedBox(height: 16),
      TextFormField(
        controller: _lugar,
        textCapitalization: TextCapitalization.words,
        decoration: const InputDecoration(
          labelText: 'Ciudad (opcional)',
          hintText: 'Ej. Huacho, Perú',
          prefixIcon: Icon(Icons.location_on_outlined),
        ),
      ),
      const SizedBox(height: 22),
      FilledButton(onPressed: _guardar, child: Text(widget.boton)),
    ],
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
                  width: 320,
                  height: 470,
                  child: _vistaPrevia(grande: true),
                ),
                const SizedBox(width: 32),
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
                const SizedBox(height: 18),
                _campos(),
              ],
            ),
    );
  }
}

class _OpcionSexo extends StatelessWidget {
  final String imagen;
  final String texto;
  final bool elegido;
  final VoidCallback onTap;

  const _OpcionSexo({
    required this.imagen,
    required this.texto,
    required this.elegido,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          decoration: BoxDecoration(
            color: elegido ? KipuColores.moradoClaro : Colors.white,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: elegido ? KipuColores.morado : const Color(0xFFCFCDE0),
              width: elegido ? 2 : 1.2,
            ),
          ),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: const BoxDecoration(
                  shape: BoxShape.circle,
                  color: Colors.white,
                ),
                clipBehavior: Clip.antiAlias,
                child: Transform.scale(
                  scale: 2.6,
                  alignment: const Alignment(0, -0.82),
                  child: Image.asset(imagen, fit: BoxFit.contain),
                ),
              ),
              const SizedBox(width: 10),
              Text(
                texto,
                style: TextStyle(
                  fontWeight: FontWeight.w600,
                  fontSize: 15,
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
