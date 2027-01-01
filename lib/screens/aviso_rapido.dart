part of 'diario_estudiantes.dart';

// Aviso rápido por WhatsApp: a las familias de quienes faltaron, llegaron
// tarde o no presentaron un trabajo. Los mensajes se configuran una vez.

typedef CasoAviso = ({Estudiante e, TipoAviso tipo});

const _nombresTipo = {
  TipoAviso.falta: ('Faltó', Color(0xFFE0697A)),
  TipoAviso.tarde: ('Tarde', Color(0xFFE9A23B)),
  TipoAviso.trabajo: ('No presentó', Color(0xFFF59E0B)),
};

/// Faltas y tardanzas de un día (yyyy-MM-dd).
Future<void> avisarAsistencia(
  BuildContext context, {
  required Curso curso,
  required String fecha,
  required List<CasoAviso> casos,
}) => hojaDiario<void>(
  context,
  _AvisoRapido(
    curso: curso,
    clave: 'dia-$fecha',
    titulo: 'Avisar a las familias',
    subtitulo: '${curso.nombre} · ${fechaLarga(DateTime.parse(fecha))}',
    fecha: _fechaMensaje(fecha),
    casos: casos,
  ),
);

/// Quienes no presentaron un trabajo: [casos] son los que no tienen nota y
/// [otros], los que se pueden agregar.
Future<void> avisarTrabajo(
  BuildContext context, {
  required Curso curso,
  required int columnaId,
  required String trabajo,
  required List<Estudiante> sinNota,
  required List<Estudiante> conNota,
}) => hojaDiario<void>(
  context,
  _AvisoRapido(
    curso: curso,
    clave: 'col-$columnaId',
    titulo: 'No presentaron el trabajo',
    subtitulo: '${curso.nombre} · $trabajo',
    trabajo: trabajo,
    casos: [for (final e in sinNota) (e: e, tipo: TipoAviso.trabajo)],
    otros: conNota,
  ),
);

/// «viernes 8 de enero», para ir en medio de una frase.
String _fechaMensaje(String f) {
  final t = fechaLarga(DateTime.parse(f));
  return t[0].toLowerCase() + t.substring(1);
}

class _AvisoRapido extends StatefulWidget {
  final Curso curso;
  final String clave, titulo, subtitulo, fecha, trabajo;
  final List<CasoAviso> casos;
  final List<Estudiante> otros;
  const _AvisoRapido({
    required this.curso,
    required this.clave,
    required this.titulo,
    required this.subtitulo,
    required this.casos,
    this.fecha = '',
    this.trabajo = '',
    this.otros = const [],
  });

  @override
  State<_AvisoRapido> createState() => _AvisoRapidoState();
}

class _AvisoRapidoState extends State<_AvisoRapido> {
  late final _casos = [...widget.casos];
  late final _otros = [...widget.otros];
  Map<TipoAviso, String> _mensajes = mensajesRapidos;
  String _docente = '';
  Set<int> _avisados = {};
  bool _listo = false, _configura = false;
  String? _error;

  late final _tipos = [
    for (final t in TipoAviso.values)
      if (widget.trabajo.isEmpty == (t != TipoAviso.trabajo)) t,
  ];
  late final _campos = {for (final t in _tipos) t: TextEditingController()};

  List<CasoAviso> get _con => [
    for (final c in _casos)
      if (contactoDe(c.e) != null) c,
  ];

  CasoAviso? get _sigue =>
      _con.where((c) => !_avisados.contains(c.e.id)).firstOrNull;

  @override
  void initState() {
    super.initState();
    _cargar();
  }

  @override
  void dispose() {
    for (final c in _campos.values) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _cargar() async {
    final m = await db.leerMensajesRapidos();
    final docente = await db.leerAjuste('nombre') ?? '';
    final ya = await db.leerAvisados(widget.curso.id, widget.clave);
    if (!mounted) return;
    setState(() {
      _mensajes = m;
      _docente = docente;
      _avisados = ya;
      _listo = true;
      // Si ya avisó a alguien que tiene nota, sigue en la lista.
      for (final e in [..._otros]) {
        if (ya.contains(e.id)) _agregar(e);
      }
    });
  }

  void _agregar(Estudiante e) {
    _otros.remove(e);
    _casos.add((e: e, tipo: TipoAviso.trabajo));
  }

  String _texto(CasoAviso c) => mensajeRapido(
    _mensajes[c.tipo]!,
    c.e,
    curso: widget.curso.nombre,
    docente: _docente,
    fecha: widget.fecha,
    trabajo: widget.trabajo,
  );

  Future<void> _enviar(CasoAviso c) async {
    var ok = false;
    try {
      ok = await abrirChat(contactoDe(c.e)!.celular, _texto(c));
    } catch (_) {}
    if (!mounted) return;
    setState(() {
      if (ok) _avisados.add(c.e.id);
      _error = ok ? null : 'No se pudo abrir WhatsApp. Prueba otra vez.';
    });
    if (ok) await _guardar();
  }

  Future<void> _guardar() =>
      db.guardarAvisados(widget.curso.id, widget.clave, {..._avisados});

  void _abrirConfigurar() => setState(() {
    for (final t in _tipos) {
      _campos[t]!.text = _mensajes[t]!;
    }
    _configura = true;
  });

  Future<void> _guardarMensajes() async {
    final m = {
      ..._mensajes,
      // Un mensaje vacío vuelve al modelo de Kipu.
      for (final t in _tipos)
        t: _campos[t]!.text.trim().isEmpty
            ? mensajesRapidos[t]!
            : _campos[t]!.text.trim(),
    };
    await db.guardarMensajesRapidos(m);
    if (!mounted) return;
    setState(() {
      _mensajes = m;
      _configura = false;
    });
  }

  void _marca(TipoAviso t, String marca) {
    final c = _campos[t]!, s = c.selection;
    final i = s.isValid ? s.start : c.text.length;
    c.value = TextEditingValue(
      text: c.text.replaceRange(i, s.isValid ? s.end : i, marca),
      selection: TextSelection.collapsed(offset: i + marca.length),
    );
  }

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      CabezaDiario(
        icono: KipuIcono.whatsapp,
        color: _verdeWhatsapp,
        titulo: _configura ? 'Mis mensajes' : widget.titulo,
        subtitulo: _configura
            ? 'Se usan en todos tus cursos'
            : widget.subtitulo,
      ),
      const SizedBox(height: 12),
      if (_listo) ..._configura ? _configurar() : _lista(),
    ],
  );

  List<Widget> _lista() {
    final sigue = _sigue;
    final sin = [
      for (final c in _casos)
        if (contactoDe(c.e) == null) c.e,
    ];
    final avisados = _con.where((c) => _avisados.contains(c.e.id)).length;
    return [
      if (_casos.isEmpty)
        const Padding(
          padding: EdgeInsets.symmetric(vertical: 16),
          child: Text(
            'Todos tienen nota en este trabajo. Si alguien no lo presentó, '
            'agrégalo.',
            style: TextStyle(color: KipuColores.gris),
          ),
        ),
      if (sigue != null) ...[
        _burbujaAviso(_texto(sigue)),
        const SizedBox(height: 10),
        _botonAviso(
          'Avisar a la familia de ${tituloNombre(sigue.e.nombres).split(' ').first}',
          () => _enviar(sigue),
        ),
        const SizedBox(height: 6),
        Text(
          'Se abre WhatsApp con el mensaje listo: toca enviar y vuelve. '
          'Avisados: $avisados de ${_con.length}.',
          style: const TextStyle(fontSize: 12.5, color: KipuColores.gris),
        ),
      ] else if (_con.isNotEmpty)
        Row(
          children: [
            const Cuadrito(KipuIcono.check, _verdeWhatsapp, tam: 32),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                _con.length == 1
                    ? 'Familia avisada.'
                    : 'Las ${_con.length} familias fueron avisadas.',
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
            ),
          ],
        ),
      if (_error != null) AvisoError(_error!),
      const SizedBox(height: 12),
      for (final c in _con)
        _FilaAviso(
          c.e,
          avisado: _avisados.contains(c.e.id),
          etiqueta: _nombresTipo[c.tipo],
          onEnviar: () => _enviar(c),
          onQuitarMarca: () {
            setState(() => _avisados.remove(c.e.id));
            _guardar();
          },
          onSacar: c.tipo == TipoAviso.trabajo && !_avisados.contains(c.e.id)
              ? () => setState(() {
                  _casos.remove(c);
                  _otros.add(c.e);
                })
              : null,
        ),
      if (sin.isNotEmpty) ...[
        RotuloDiario('Sin celular · ${sin.length}'),
        Text(
          '${sin.map(_nombre).join(' · ')}. Agrégalo en la ficha del '
          'estudiante.',
          style: const TextStyle(fontSize: 13.5),
        ),
      ],
      const SizedBox(height: 10),
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          _BotonReunion(
            KipuIcono.editar,
            'Cambiar mensajes',
            KipuColores.morado,
            _abrirConfigurar,
          ),
          if (_otros.isNotEmpty)
            _BotonReunion(
              KipuIcono.agregar,
              'Agregar estudiante',
              ColorAccion.agregar,
              () async {
                final e = await elegirOpcion<Estudiante>(
                  context,
                  icono: KipuIcono.estudiantes,
                  color: _verdeWhatsapp,
                  titulo: '¿Quién no lo presentó?',
                  opciones: [for (final e in _otros) (e, _nombre(e))],
                );
                if (e != null && mounted) setState(() => _agregar(e));
              },
            ),
        ],
      ),
    ];
  }

  List<Widget> _configurar() => [
    for (final t in _tipos) ...[
      RotuloDiario(switch (t) {
        TipoAviso.falta => 'Cuando falta',
        TipoAviso.tarde => 'Cuando llega tarde',
        TipoAviso.trabajo => 'Cuando no presenta un trabajo',
      }),
      TextField(
        key: Key('mensaje-${t.name}'),
        controller: _campos[t],
        minLines: 3,
        maxLines: 8,
        textCapitalization: TextCapitalization.sentences,
        style: const TextStyle(fontSize: 14, height: 1.35),
      ),
      const SizedBox(height: 8),
      Wrap(
        spacing: 6,
        runSpacing: 6,
        children: [
          for (final (boton, marca) in marcasRapidas(t))
            _chipAviso(boton, () => _marca(t, marca)),
          _chipAviso(
            'Volver al modelo',
            () => _campos[t]!.text = mensajesRapidos[t]!,
          ),
        ],
      ),
    ],
    const SizedBox(height: 10),
    const Text(
      'Lo que está entre llaves se cambia solo en cada mensaje.',
      style: TextStyle(fontSize: 12.5, color: KipuColores.gris),
    ),
    const SizedBox(height: 14),
    _botonAviso('Guardar mensajes', _guardarMensajes),
    TextButton(
      onPressed: () => setState(() => _configura = false),
      child: const Text('Cancelar', style: TextStyle(color: KipuColores.gris)),
    ),
  ];
}
