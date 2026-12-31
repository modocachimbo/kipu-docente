part of 'registro.dart';

// Plan de refuerzo: grupos por competencia o evaluación, con meta y
// actividades editables. Los datos están en data/refuerzo.dart.

Future<void> _planRefuerzo(
  BuildContext context, {
  required CursoConColegio datos,
  required int periodo,
  required String nombrePeriodo,
  required List<GrupoRefuerzo> grupos,
  required Map<String, Color> tonos,
  required bool porCompetencia,
  required bool hayNotas,
  String? abierto,
}) async {
  final ajustes = await db.leerRefuerzo(datos.curso.id, periodo);
  if (!context.mounted) return;
  await _hoja<void>(
    context,
    _PlanRefuerzo(
      datos: datos,
      periodo: periodo,
      nombrePeriodo: nombrePeriodo,
      grupos: grupos,
      tonos: tonos,
      porCompetencia: porCompetencia,
      hayNotas: hayNotas,
      ajustes: ajustes,
      abierto: abierto,
    ),
    ancho: 680,
  );
}

class _PlanRefuerzo extends StatefulWidget {
  final CursoConColegio datos;
  final int periodo;
  final String nombrePeriodo;
  final List<GrupoRefuerzo> grupos;
  final Map<String, Color> tonos;
  final bool porCompetencia;
  final bool hayNotas;
  final Map<String, AjusteRefuerzo> ajustes;
  final String? abierto;
  const _PlanRefuerzo({
    required this.datos,
    required this.periodo,
    required this.nombrePeriodo,
    required this.grupos,
    required this.tonos,
    required this.porCompetencia,
    required this.hayNotas,
    required this.ajustes,
    this.abierto,
  });

  @override
  State<_PlanRefuerzo> createState() => _PlanRefuerzoState();
}

typedef _CamposRefuerzo = ({
  TextEditingController meta,
  TextEditingController actividades,
  TextEditingController cuando,
});

class _PlanRefuerzoState extends State<_PlanRefuerzo> {
  static const _tono = Color(0xFFF59E0B);
  late final _ajustes = {...widget.ajustes};
  late String? _abierto =
      widget.abierto ?? (widget.grupos.isEmpty ? null : widget.grupos.first.id);
  final _campos = <String, _CamposRefuerzo>{};
  final _porGuardar = <String>{};
  Timer? _espera;

  AjusteRefuerzo _de(String id) => _ajustes[id] ?? const AjusteRefuerzo();

  @override
  void initState() {
    super.initState();
    for (final g in widget.grupos) {
      final a = _de(g.id);
      _campos[g.id] = (
        meta: TextEditingController(text: a.meta ?? g.meta),
        actividades: TextEditingController(
          text: a.actividades ?? g.actividades.join('\n'),
        ),
        cuando: TextEditingController(text: a.cuando),
      );
    }
  }

  @override
  void dispose() {
    _guardar();
    for (final c in _campos.values) {
      c.meta.dispose();
      c.actividades.dispose();
      c.cuando.dispose();
    }
    super.dispose();
  }

  Future<void> _guardar() async {
    _espera?.cancel();
    if (_porGuardar.isEmpty) return;
    final l = {for (final id in _porGuardar) id: _de(id)};
    _porGuardar.clear();
    await db.guardarRefuerzo(widget.datos.curso.id, widget.periodo, l);
  }

  /// Los cambios se guardan solos, un momento después de escribir.
  void _cambiar(String id, AjusteRefuerzo a) {
    setState(() => _ajustes[id] = a);
    _porGuardar.add(id);
    _espera?.cancel();
    _espera = Timer(const Duration(milliseconds: 600), _guardar);
  }

  void _escribio(GrupoRefuerzo g) {
    final c = _campos[g.id]!, a = _de(g.id);
    _cambiar(
      g.id,
      AjusteRefuerzo(
        // Igual a lo propuesto no se guarda.
        meta: c.meta.text == g.meta ? null : c.meta.text,
        actividades: c.actividades.text == g.actividades.join('\n')
            ? null
            : c.actividades.text,
        cuando: c.cuando.text,
        fuera: a.fuera,
        incluido: a.incluido,
      ),
    );
  }

  void _restaurar(GrupoRefuerzo g) {
    final c = _campos[g.id]!;
    c.meta.text = g.meta;
    c.actividades.text = g.actividades.join('\n');
    _escribio(g);
  }

  List<EnRefuerzo> _elegidos(GrupoRefuerzo g) => [
    for (final e in g.estudiantes)
      if (!_de(g.id).fuera.contains(e.estudiante.id)) e,
  ];

  List<GrupoRefuerzo> get _enPlan => [
    for (final g in widget.grupos)
      if (_de(g.id).incluido && _elegidos(g).isNotEmpty) g,
  ];

  Future<void> _descargar() async {
    await _guardar();
    final docente = await db.leerAjuste('nombre') ?? '';
    final firma = await db.leerFirmaDocente();
    final cur = widget.datos.curso;
    final grupos = [
      for (final g in _enPlan)
        (
          codigo: g.codigo,
          titulo: g.titulo,
          color: widget.tonos[g.id] ?? _tono,
          meta: _campos[g.id]!.meta.text.trim(),
          actividades: [
            for (final l in _campos[g.id]!.actividades.text.split('\n'))
              if (l.trim().isNotEmpty) l.trim(),
          ],
          cuando: _campos[g.id]!.cuando.text.trim(),
          estudiantes: _elegidos(g),
        ),
    ];
    if (!mounted) return;
    await descargarArchivo(
      context,
      nombre:
          'Plan de refuerzo ${cur.nombre} ${_gradoCorto(cur)} '
          '${widget.nombrePeriodo}',
      tipo: TipoArchivo.pdf,
      que: 'Plan de refuerzo',
      crear: () => pdfRefuerzo(
        grupos: grupos,
        curso: '${cur.nombre} · ${_gradoCorto(cur)}',
        colegio: widget.datos.colegio.nombre,
        periodo: widget.nombrePeriodo,
        docente: docente,
        firma: firma,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final w = widget;
    final enPlan = _enPlan;
    final personas = {
      for (final g in enPlan)
        for (final e in _elegidos(g)) e.estudiante.id,
    }.length;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _CabezaHoja(
          icono: KipuIcono.diana,
          color: _tono,
          titulo: 'Plan de refuerzo',
          subtitulo:
              '${w.datos.curso.nombre} · ${_gradoCorto(w.datos.curso)} · '
              '${w.nombrePeriodo}',
        ),
        const SizedBox(height: 14),
        if (w.grupos.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 28),
            child: Column(
              children: [
                Cuadrito(
                  w.hayNotas ? KipuIcono.check : KipuIcono.columna,
                  w.hayNotas ? _verde : _tono,
                  tam: 56,
                ),
                const SizedBox(height: 14),
                Text(
                  w.hayNotas
                      ? 'Nadie necesita refuerzo en este periodo'
                      : 'Aún no hay notas en este periodo',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  w.hayNotas
                      ? 'No hay estudiantes en proceso ni en inicio.'
                      : 'Pon notas y Kipu arma los grupos solo.',
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: KipuColores.gris),
                ),
              ],
            ),
          )
        else ...[
          Text(
            '${w.porCompetencia ? 'Cada grupo reúne a quienes les falta la misma competencia.' : 'Cada grupo reúne a quienes necesitan repasar la misma '
                      'evaluación.'} '
            'Cambia lo que quieras: se guarda solo.',
            style: const TextStyle(
              fontSize: 13.5,
              height: 1.35,
              color: KipuColores.gris,
            ),
          ),
          const SizedBox(height: 12),
          for (final g in w.grupos) _tarjeta(g),
          const SizedBox(height: 4),
          FilledButton.icon(
            onPressed: enPlan.isEmpty ? null : _descargar,
            icon: const KipuIcon(
              KipuIcono.descargar,
              size: 19,
              color: Colors.white,
            ),
            label: Text(
              enPlan.isEmpty
                  ? 'Elige al menos un grupo'
                  : 'Descargar PDF · $personas '
                        '${personas == 1 ? 'estudiante' : 'estudiantes'}',
            ),
          ),
        ],
      ],
    );
  }

  Widget _tarjeta(GrupoRefuerzo g) {
    final tono = widget.tonos[g.id] ?? _tono;
    final oscuro = Color.lerp(tono, Colors.black, .25)!;
    final a = _de(g.id), c = _campos[g.id]!;
    final abierto = _abierto == g.id;
    final elegidos = _elegidos(g);
    final inicio = elegidos.where((e) => e.inicio).length;
    final proceso = elegidos.length - inicio;

    Widget rotulo(KipuIcono i, String t) => Padding(
      padding: const EdgeInsets.only(top: 14, bottom: 6),
      child: Row(
        children: [
          KipuIcon(i, size: 17, color: oscuro),
          const SizedBox(width: 7),
          Text(
            t,
            style: TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w600,
              color: oscuro,
            ),
          ),
        ],
      ),
    );

    Widget campo(
      TextEditingController ctrl, {
      String? pista,
      int min = 1,
      int max = 1,
      int largo = 300,
    }) => TextField(
      controller: ctrl,
      minLines: min,
      maxLines: max,
      maxLength: largo,
      textCapitalization: TextCapitalization.sentences,
      onChanged: (_) => _escribio(g),
      style: const TextStyle(fontSize: 14, height: 1.4),
      decoration: InputDecoration(
        hintText: pista,
        counterText: '',
        filled: true,
        fillColor: Colors.white,
        contentPadding: const EdgeInsets.all(12),
      ),
    );

    return AnimatedOpacity(
      key: ValueKey(g.id),
      duration: const Duration(milliseconds: 150),
      opacity: a.incluido ? 1 : .55,
      child: Container(
        margin: const EdgeInsets.only(bottom: 10),
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: Color.lerp(tono, Colors.white, .92),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Material(
          color: Colors.transparent,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              InkWell(
                onTap: () => setState(() => _abierto = abierto ? null : g.id),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(12, 12, 8, 12),
                  child: Row(
                    children: [
                      Container(
                        height: 40,
                        constraints: const BoxConstraints(
                          minWidth: 44,
                          maxWidth: 76,
                        ),
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        decoration: BoxDecoration(
                          color: tono,
                          borderRadius: BorderRadius.circular(13),
                        ),
                        child: Center(
                          widthFactor: 1,
                          child: Text(
                            g.codigo,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              g.titulo,
                              maxLines: abierto ? 6 : 2,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 15,
                                height: 1.2,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              elegidos.isEmpty
                                  ? 'Sin estudiantes'
                                  : [
                                      if (inicio > 0) '$inicio en inicio',
                                      if (proceso > 0) '$proceso en proceso',
                                    ].join(' · '),
                              style: TextStyle(fontSize: 13, color: oscuro),
                            ),
                          ],
                        ),
                      ),
                      Tooltip(
                        message: a.incluido
                            ? 'Quitar del plan'
                            : 'Poner en el plan',
                        child: Checkbox(
                          value: a.incluido,
                          activeColor: tono,
                          onChanged: (v) =>
                              _cambiar(g.id, a.copiar(incluido: v)),
                        ),
                      ),
                      AnimatedRotation(
                        turns: abierto ? .5 : 0,
                        duration: const Duration(milliseconds: 150),
                        child: KipuIcon(
                          KipuIcono.abajo,
                          size: 18,
                          color: oscuro,
                        ),
                      ),
                      const SizedBox(width: 4),
                    ],
                  ),
                ),
              ),
              if (abierto)
                Padding(
                  padding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Wrap(
                        spacing: 7,
                        runSpacing: 7,
                        children: [
                          for (final e in g.estudiantes)
                            _ficha(g, e, a.fuera.contains(e.estudiante.id)),
                        ],
                      ),
                      rotulo(KipuIcono.diana, 'Meta'),
                      campo(c.meta, min: 2, max: 5),
                      rotulo(KipuIcono.rubrica, 'Actividades, una por línea'),
                      campo(c.actividades, min: 3, max: 10, largo: 900),
                      rotulo(KipuIcono.calendario, '¿Cuándo?'),
                      campo(
                        c.cuando,
                        pista: 'Por ejemplo: martes y jueves, 2:00 p. m.',
                        largo: 90,
                      ),
                      if (a.meta != null || a.actividades != null)
                        Align(
                          alignment: Alignment.centerLeft,
                          child: Padding(
                            padding: const EdgeInsets.only(top: 6),
                            child: TextButton.icon(
                              onPressed: () => _restaurar(g),
                              icon: KipuIcon(
                                KipuIcono.refrescar,
                                size: 16,
                                color: oscuro,
                              ),
                              label: Text(
                                'Volver a lo que propone Kipu',
                                style: TextStyle(color: oscuro),
                              ),
                            ),
                          ),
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

  /// Un estudiante del grupo. Al tocarlo sale o vuelve a entrar.
  Widget _ficha(GrupoRefuerzo g, EnRefuerzo e, bool fuera) {
    final color = e.inicio ? _rojo : const Color(0xFFB8690B);
    final a = _de(g.id);
    final id = e.estudiante.id;
    return Tooltip(
      message: fuera ? 'Volver a poner en el grupo' : 'Quitar del grupo',
      child: Material(
        color: fuera ? Colors.transparent : Colors.white,
        shape: StadiumBorder(
          side: BorderSide(color: Color.lerp(color, Colors.white, .7)!),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => _cambiar(
            g.id,
            a.copiar(
              fuera: fuera ? ({...a.fuera}..remove(id)) : {...a.fuera, id},
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 9, 12, 9),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  mostrarNumero(e.valor),
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    color: fuera ? KipuColores.gris : color,
                  ),
                ),
                const SizedBox(width: 7),
                Flexible(
                  child: Text(
                    '${apellidoCorto(e.estudiante.apellidos)}, '
                    '${tituloNombre(e.estudiante.nombres).split(' ').first}',
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 13.5,
                      color: fuera ? KipuColores.gris : KipuColores.tinta,
                      decoration: fuera ? TextDecoration.lineThrough : null,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
