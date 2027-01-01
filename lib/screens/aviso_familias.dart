part of 'diario_estudiantes.dart';

// Un mismo aviso para todas las familias de un curso, que se envía una por
// una por WhatsApp. Datos y plantillas en data/aviso_familias.dart.

const _verdeWhatsapp = Color(0xFF25A35A);

/// Abre el chat con el mensaje escrito. Las pruebas ponen uno de mentira.
Future<bool> Function(String celular, String texto) abrirChat = (c, t) =>
    launchUrl(
      Uri.https('wa.me', '/${_internacional(c)}', {'text': t}),
      mode: LaunchMode.externalApplication,
    );

Future<void> avisarFamilias(
  BuildContext context, {
  int? cursoId,
  int? colegioId,
}) => hojaDiario<void>(
  context,
  _AvisoFamilias(cursoId: cursoId, colegioId: colegioId),
);

class _AvisoFamilias extends StatefulWidget {
  final int? cursoId;
  final int? colegioId;
  const _AvisoFamilias({this.cursoId, this.colegioId});

  @override
  State<_AvisoFamilias> createState() => _AvisoFamiliasState();
}

class _AvisoFamiliasState extends State<_AvisoFamilias> {
  final _texto = TextEditingController();
  int? _curso;
  String _nombreCurso = '', _docente = '';
  List<Estudiante> _con = const [], _sin = const [];
  Set<int> _enviados = {};

  /// Los que se dejan para después, solo mientras la ventana está abierta.
  final _luego = <int>{};
  int _hoja = 0;
  String? _error;

  List<Estudiante> get _faltan => [
    for (final e in _con)
      if (!_enviados.contains(e.id)) e,
  ];

  Estudiante? get _sigue =>
      _faltan.where((e) => !_luego.contains(e.id)).firstOrNull ??
      _faltan.firstOrNull;

  @override
  void initState() {
    super.initState();
    if (widget.cursoId != null) _cargar(widget.cursoId);
  }

  @override
  void dispose() {
    _guardar();
    _texto.dispose();
    super.dispose();
  }

  /// Se guarda al enviar, al cambiar de curso y al cerrar.
  Future<void> _guardar() async {
    final c = _curso;
    if (c == null) return;
    await db.guardarAvisoFamilias(
      c,
      AvisoFamilias(texto: _texto.text, enviados: {..._enviados}),
    );
  }

  Future<void> _cargar(int? id) async {
    await _guardar();
    if (id == null) {
      if (mounted) setState(() => _curso = null);
      return;
    }
    final (curso, _) = await db.cursoYColegio(id);
    final docente = await db.leerAjuste('nombre') ?? '';
    final aviso = await db.leerAvisoFamilias(id);
    final l = [
      for (final e in await db.verEstudiantes(id).first)
        if (e.hasta == null) e,
    ];
    if (!mounted) return;
    setState(() {
      _curso = id;
      _nombreCurso = curso.nombre;
      _docente = docente;
      _con = [
        for (final e in l)
          if (contactoDe(e) != null) e,
      ];
      _sin = [
        for (final e in l)
          if (contactoDe(e) == null) e,
      ];
      _enviados = {...aviso.enviados};
      _luego.clear();
      _texto.text = aviso.texto;
      _error = null;
      // Si dejó un aviso a medias, sigue donde se quedó.
      _hoja = _enviados.isNotEmpty && _faltan.isNotEmpty ? 1 : 0;
    });
  }

  Future<void> _plantilla(String cuerpo) async {
    final nuevo = textoPlantilla(cuerpo, _nombreCurso, _docente);
    final t = _texto.text.trim();
    // Lo que escribió el docente no se cambia sin preguntar.
    final propio =
        t.isNotEmpty &&
        !plantillasAviso.any(
          (p) => textoPlantilla(p.$2, _nombreCurso, _docente).trim() == t,
        );
    if (propio &&
        await preguntar(
              context,
              titulo: '¿Cambiar el mensaje?',
              texto: 'Se reemplaza lo que escribiste por este modelo.',
              accion: 'Cambiar',
              color: _verdeWhatsapp,
            ) !=
            true) {
      return;
    }
    if (!mounted) return;
    setState(() {
      _texto.text = nuevo;
      _error = null;
    });
  }

  void _marca(String marca) {
    final t = _texto.text, s = _texto.selection;
    final i = s.isValid ? s.start : t.length;
    _texto.value = TextEditingValue(
      text: t.replaceRange(i, s.isValid ? s.end : i, marca),
      selection: TextSelection.collapsed(offset: i + marca.length),
    );
    setState(() {});
  }

  bool _listo() {
    final falta = faltaCompletar(_texto.text);
    final error = _texto.text.trim().isEmpty
        ? 'Escribe el mensaje'
        : falta.isNotEmpty
        ? 'Completa o borra: ${falta.join(', ')}'
        : null;
    setState(() {
      _error = error;
      _hoja = error == null ? 1 : 0;
    });
    if (error == null) _guardar();
    return error == null;
  }

  Future<void> _enviar(Estudiante e) async {
    if (!_listo()) return;
    var ok = false;
    try {
      ok = await abrirChat(contactoDe(e)!.celular, mensajePara(_texto.text, e));
    } catch (_) {}
    if (!mounted) return;
    setState(() {
      if (ok) _enviados.add(e.id);
      _error = ok ? null : 'No se pudo abrir WhatsApp. Prueba otra vez.';
    });
    if (ok) await _guardar();
  }

  Future<void> _otroAviso() async {
    final si = await preguntar(
      context,
      titulo: '¿Empezar otro aviso?',
      texto: 'Se borran este mensaje y las marcas de enviado.',
      accion: 'Empezar',
      color: _verdeWhatsapp,
    );
    if (si != true || !mounted) return;
    setState(() {
      _texto.clear();
      _enviados.clear();
      _luego.clear();
      _hoja = 0;
      _error = null;
    });
    await _guardar();
  }

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      CabezaDiario(
        icono: KipuIcono.whatsapp,
        color: _verdeWhatsapp,
        titulo: 'Avisar a las familias',
        subtitulo: 'El mismo mensaje, una familia a la vez',
      ),
      const SizedBox(height: 14),
      ElegirCurso(
        cursoId: _curso,
        colegioId: widget.colegioId,
        vacio: 'Elige el curso',
        onCambio: _cargar,
      ),
      if (_curso != null) ...[
        const SizedBox(height: 10),
        KipuSegmentos(
          [
            'Mensaje',
            'Enviar · ${_con.length - _faltan.length} de ${_con.length}',
          ],
          _hoja,
          (i) => i == 1 ? _listo() : setState(() => _hoja = 0),
        ),
        ..._hoja == 0 ? _mensaje() : _envio(),
      ],
    ],
  );

  List<Widget> _mensaje() {
    final ejemplo = _con.firstOrNull;
    return [
      const RotuloDiario('Empieza con un modelo'),
      Wrap(
        spacing: 6,
        runSpacing: 6,
        children: [
          for (final (boton, cuerpo) in plantillasAviso)
            _chipAviso(boton, () => _plantilla(cuerpo)),
        ],
      ),
      const SizedBox(height: 14),
      TextField(
        key: const Key('aviso'),
        controller: _texto,
        minLines: 5,
        maxLines: 12,
        textCapitalization: TextCapitalization.sentences,
        onChanged: (_) => setState(() => _error = null),
        decoration: InputDecoration(
          labelText: 'Mensaje',
          alignLabelWithHint: true,
          errorText: _error,
        ),
      ),
      const SizedBox(height: 8),
      Dictado(
        key: ValueKey(('aviso', _curso)),
        campo: _texto,
        color: _verdeWhatsapp,
        alCambiar: () => setState(() => _error = null),
      ),
      const RotuloDiario('Agregar un nombre que cambia en cada mensaje'),
      Wrap(
        spacing: 6,
        runSpacing: 6,
        children: [
          _chipAviso('Apoderado', () => _marca(marcaFamilia)),
          _chipAviso('Estudiante', () => _marca(marcaEstudiante)),
        ],
      ),
      if (ejemplo != null && _texto.text.trim().isNotEmpty) ...[
        RotuloDiario('Así le llega a la familia de ${_nombre(ejemplo)}'),
        _burbujaAviso(mensajePara(_texto.text, ejemplo)),
      ],
      if (_enviados.isNotEmpty) ...[
        const SizedBox(height: 10),
        Text(
          'Ya lo enviaste a ${_con.length - _faltan.length}. Si lo cambias, '
          'solo cambia para las que faltan.',
          style: const TextStyle(fontSize: 12.5, color: KipuColores.gris),
        ),
      ],
      const SizedBox(height: 16),
      _botonAviso('Elegir a quién enviar', _listo),
    ];
  }

  List<Widget> _envio() {
    final e = _sigue;
    final c = e == null ? null : contactoDe(e)!;
    return [
      const SizedBox(height: 14),
      if (_con.isEmpty)
        const _Vacio(
          KipuIcono.familia,
          'Ninguna familia de este curso tiene celular. Agrégalo en la ficha '
          'de cada estudiante.',
        )
      else if (e == null) ...[
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Color.lerp(_verdeWhatsapp, Colors.white, .9),
            borderRadius: BorderRadius.circular(18),
          ),
          child: const Row(
            children: [
              Cuadrito(KipuIcono.check, _verdeWhatsapp),
              SizedBox(width: 12),
              Expanded(
                child: Text(
                  'Abriste el chat de todas las familias con celular.',
                  style: TextStyle(fontWeight: FontWeight.w600),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        _botonAviso('Empezar otro aviso', _otroAviso),
      ] else ...[
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: Color.lerp(_verdeWhatsapp, Colors.white, .92),
            borderRadius: BorderRadius.circular(18),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  AvatarEstudiante(e, tam: 40),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Sigue',
                          style: TextStyle(
                            fontSize: 12,
                            color: KipuColores.gris,
                          ),
                        ),
                        Text(
                          _nombre(e),
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Text(
                          _contacto(c!),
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
              const SizedBox(height: 12),
              _burbujaAviso(mensajePara(_texto.text, e)),
              const SizedBox(height: 12),
              _botonAviso('Abrir WhatsApp', () => _enviar(e)),
              if (_faltan.length > 1)
                TextButton(
                  onPressed: () => setState(() {
                    // Al dar la vuelta, empieza otra vez por los dejados.
                    _luego.add(e.id);
                    if (_faltan.every((x) => _luego.contains(x.id))) {
                      _luego
                        ..clear()
                        ..add(e.id);
                    }
                  }),
                  child: const Text(
                    'Dejar para después',
                    style: TextStyle(color: KipuColores.gris),
                  ),
                ),
            ],
          ),
        ),
      ],
      if (_error != null) AvisoError(_error!),
      if (_con.isNotEmpty) ...[
        const SizedBox(height: 10),
        const Text(
          'En WhatsApp toca enviar y vuelve a Kipu. Aquí se marca al abrir el '
          'chat; si al final no lo enviaste, toca el check para quitarlo.',
          style: TextStyle(fontSize: 12.5, color: KipuColores.gris),
        ),
        const RotuloDiario('Familias'),
        for (final x in _con)
          _FilaAviso(
            x,
            avisado: _enviados.contains(x.id),
            onEnviar: () => _enviar(x),
            onQuitarMarca: () {
              setState(() => _enviados.remove(x.id));
              _guardar();
            },
          ),
      ],
      if (_sin.isNotEmpty) ...[
        RotuloDiario('Sin celular · ${_sin.length}'),
        Text(
          _sin.map(_nombre).join(' · '),
          style: const TextStyle(fontSize: 13.5),
        ),
        const SizedBox(height: 4),
        const Text(
          'Agrega el celular del apoderado en la ficha del estudiante.',
          style: TextStyle(fontSize: 12.5, color: KipuColores.gris),
        ),
      ],
      if (e != null && _enviados.isNotEmpty) ...[
        const SizedBox(height: 10),
        TextButton(
          onPressed: _otroAviso,
          child: const Text(
            'Empezar otro aviso',
            style: TextStyle(color: _verdeWhatsapp),
          ),
        ),
      ],
    ];
  }
}

String _contacto(({String nombre, String celular}) c) =>
    [if (c.nombre.isNotEmpty) c.nombre, c.celular].join(' · ');

/// Una familia de la lista: abre su chat o quita la marca de enviado.
class _FilaAviso extends StatelessWidget {
  final Estudiante e;
  final bool avisado;
  final (String, Color)? etiqueta;
  final VoidCallback onEnviar;
  final VoidCallback onQuitarMarca;
  final VoidCallback? onSacar;
  const _FilaAviso(
    this.e, {
    required this.avisado,
    required this.onEnviar,
    required this.onQuitarMarca,
    this.etiqueta,
    this.onSacar,
  });

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 4),
    child: Row(
      children: [
        AvatarEstudiante(e, tam: 34),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                _nombre(e),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                ),
              ),
              Text.rich(
                TextSpan(
                  children: [
                    if (etiqueta != null)
                      TextSpan(
                        text: '${etiqueta!.$1} · ',
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          color: Color.lerp(etiqueta!.$2, Colors.black, .25),
                        ),
                      ),
                    TextSpan(text: _contacto(contactoDe(e)!)),
                  ],
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 12.5, color: KipuColores.gris),
              ),
            ],
          ),
        ),
        if (onSacar != null)
          IconButton(
            tooltip: 'Sí lo presentó',
            onPressed: onSacar,
            icon: const KipuIcon(
              KipuIcono.cerrar,
              size: 15,
              color: KipuColores.gris,
            ),
          ),
        IconButton(
          tooltip: avisado
              ? 'Quitar la marca de enviado'
              : 'Enviar por WhatsApp',
          style: avisado
              ? null
              : IconButton.styleFrom(
                  backgroundColor: Color.lerp(
                    _verdeWhatsapp,
                    Colors.white,
                    .88,
                  ),
                ),
          onPressed: avisado ? onQuitarMarca : onEnviar,
          icon: KipuIcon(
            avisado ? KipuIcono.check : KipuIcono.whatsapp,
            size: 19,
            color: _verdeWhatsapp,
          ),
        ),
      ],
    ),
  );
}

Widget _chipAviso(String texto, VoidCallback onTap) => ActionChip(
  label: Text(texto),
  labelStyle: const TextStyle(
    fontSize: 13,
    fontWeight: FontWeight.w600,
    color: KipuColores.tinta,
  ),
  backgroundColor: Color.lerp(_verdeWhatsapp, Colors.white, .9),
  side: BorderSide.none,
  onPressed: onTap,
);

Widget _burbujaAviso(String texto) => Container(
  padding: const EdgeInsets.all(12),
  decoration: BoxDecoration(
    color: const Color(0xFFDDF6D8),
    borderRadius: BorderRadius.circular(14),
  ),
  child: Text(texto, style: const TextStyle(fontSize: 13.5, height: 1.35)),
);

Widget _botonAviso(String texto, VoidCallback onTap) => FilledButton(
  style: FilledButton.styleFrom(
    backgroundColor: _verdeWhatsapp,
    padding: const EdgeInsets.symmetric(vertical: 14),
  ),
  onPressed: onTap,
  child: Text(texto, textAlign: TextAlign.center),
);

/// Acceso al aviso, arriba de las reuniones.
class _TarjetaAviso extends StatelessWidget {
  final VoidCallback onTap;
  const _TarjetaAviso(this.onTap);

  @override
  Widget build(BuildContext context) => Material(
    color: Colors.white,
    borderRadius: BorderRadius.circular(18),
    child: InkWell(
      borderRadius: BorderRadius.circular(18),
      onTap: onTap,
      child: const Padding(
        padding: EdgeInsets.all(14),
        child: Row(
          children: [
            Cuadrito(KipuIcono.whatsapp, _verdeWhatsapp, tam: 40),
            SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Avisar a las familias',
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                  ),
                  Text(
                    'El mismo mensaje para todo un curso, por WhatsApp',
                    style: TextStyle(fontSize: 13, color: KipuColores.gris),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
