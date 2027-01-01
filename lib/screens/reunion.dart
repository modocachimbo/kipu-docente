part of 'diario_estudiantes.dart';

// Reuniones con la familia: citación y acta. Los datos están en
// data/reuniones.dart y los PDF en reunion_exportar.dart.

const _rosa = Color(0xFFE84393);
const _naranjaReunion = Color(0xFFE07B1F);

class Reuniones extends StatefulWidget {
  const Reuniones({super.key});

  @override
  State<Reuniones> createState() => ReunionesState();
}

class ReunionesState extends State<Reuniones> with _FiltroPestana<Reuniones> {
  late final _datos = db.verDatosReuniones();

  void nueva() =>
      editarReunion(context, cursoId: _curso, colegioId: _colegioSel);

  @override
  Widget build(BuildContext context) => StreamBuilder<Map<int, DatosReunion>>(
    stream: _datos,
    builder: (context, datos) => StreamBuilder<List<AnecdotaCompleta>>(
      stream: db.verAnecdotas(cursoId: _curso, reuniones: true),
      builder: (context, snap) {
        final de = datos.data ?? const <int, DatosReunion>{};
        final lista = [
          for (final x in snap.data ?? const <AnecdotaCompleta>[])
            if (_ve(x.$3)) x,
        ];
        // Primero lo que viene, de la más próxima a la más lejana.
        final citadas = [
          for (final x in lista.reversed)
            if (de[x.$1.id]?.estado == EstadoReunion.citada) x,
        ];
        final hechas = [
          for (final x in lista)
            if (!citadas.contains(x)) x,
        ];
        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 96),
          children: [
            _filtro(),
            const SizedBox(height: 12),
            _TarjetaAviso(
              () => avisarFamilias(
                context,
                cursoId: _curso,
                colegioId: _colegioSel,
              ),
            ),
            const SizedBox(height: 12),
            if (snap.hasData && lista.isEmpty)
              const _Vacio(
                KipuIcono.familia,
                'Cita a una familia con fecha, hora y motivo. Cuando se '
                'reúnan, llenas el acta con los acuerdos. Las dos salen en '
                'PDF.',
              ),
            if (citadas.isNotEmpty) ...[
              const RotuloDiario('Citaciones'),
              for (final x in citadas)
                _TarjetaReunion(x, de[x.$1.id]!, conCurso: true),
            ],
            if (hechas.isNotEmpty) ...[
              if (citadas.isNotEmpty) const RotuloDiario('Anteriores'),
              for (final x in hechas)
                _TarjetaReunion(
                  x,
                  de[x.$1.id] ?? const DatosReunion(),
                  conCurso: true,
                ),
            ],
          ],
        );
      },
    ),
  );
}

/// Las reuniones de un estudiante, para su ficha.
class ReunionesDe extends StatefulWidget {
  final Estudiante estudiante;
  const ReunionesDe(this.estudiante, {super.key});

  @override
  State<ReunionesDe> createState() => _ReunionesDeState();
}

class _ReunionesDeState extends State<ReunionesDe> {
  late final _datos = db.verDatosReuniones();
  late final _lista = db.verAnecdotas(
    estudianteId: widget.estudiante.id,
    reuniones: true,
  );

  @override
  Widget build(BuildContext context) => StreamBuilder<Map<int, DatosReunion>>(
    stream: _datos,
    builder: (context, datos) => StreamBuilder<List<AnecdotaCompleta>>(
      stream: _lista,
      builder: (context, s) {
        final l = s.data ?? const <AnecdotaCompleta>[];
        if (l.isEmpty) {
          return const Padding(
            padding: EdgeInsets.only(bottom: 8),
            child: Text(
              'Sin reuniones todavía.',
              style: TextStyle(fontSize: 13, color: KipuColores.gris),
            ),
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final x in l)
              _TarjetaReunion(x, datos.data?[x.$1.id] ?? const DatosReunion()),
          ],
        );
      },
    ),
  );
}

class _TarjetaReunion extends StatelessWidget {
  final AnecdotaCompleta reunion;
  final DatosReunion datos;

  /// En Mi diario va con la foto, el nombre y el curso del estudiante.
  final bool conCurso;
  const _TarjetaReunion(this.reunion, this.datos, {this.conCurso = false});

  @override
  Widget build(BuildContext context) {
    final (a, e, c) = reunion;
    final hoy = claveFecha(DateTime.now());
    final filtro = FiltroDiario.de(context);
    final (texto, color) = datos.faltaActa(a.fecha, hoy)
        ? ('Falta el acta', const Color(0xFFC2334A))
        : switch (datos.estado) {
            EstadoReunion.citada => (
              a.fecha == hoy ? 'Es hoy' : 'Citada',
              _naranjaReunion,
            ),
            EstadoReunion.hecha => ('Realizada', const Color(0xFF0E7A5F)),
            EstadoReunion.noAsistio => ('No asistió', const Color(0xFF6E6A80)),
          };
    final cuando = [
      fechaCorta(a.fecha),
      if (datos.hora != null) horaBonita(datos.hora!),
    ].join(', ');
    final varios = conCurso && filtro != null && filtro.varios;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: conCurso ? Colors.white : KipuColores.fondo,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        child: InkWell(
          onTap: () => editarReunion(context, reunion: a, estudiante: e),
          child: Container(
            decoration: varios
                ? BoxDecoration(
                    border: Border(
                      left: BorderSide(
                        color: filtro.colorDe(c.colegioId),
                        width: 4,
                      ),
                    ),
                  )
                : null,
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (conCurso) ...[
                  AvatarEstudiante(e, tam: 38),
                  const SizedBox(width: 12),
                ],
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              conCurso ? _nombre(e) : cuando,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 9,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: Color.lerp(color, Colors.white, .87),
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Text(
                              texto,
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: Color.lerp(color, Colors.black, .15),
                              ),
                            ),
                          ),
                        ],
                      ),
                      Text(
                        [
                          if (conCurso) cuando,
                          if (datos.lugar.isNotEmpty) datos.lugar,
                          if ((a.apoderado ?? '').isNotEmpty) a.apoderado!,
                          if (conCurso) _textoCurso(c),
                          if (varios && filtro.colegio == null)
                            ?filtro.nombreDe(c.colegioId),
                        ].join(' · '),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 12.5,
                          color: KipuColores.gris,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        a.texto,
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                      ),
                      if ((a.acuerdos ?? '').isNotEmpty)
                        _Linea('Acuerdos', a.acuerdos!, KipuColores.tinta),
                      if (a.seguimiento != null)
                        _Linea(
                          'Seguimiento',
                          fechaCorta(a.seguimiento!),
                          a.seguimiento!.compareTo(hoy) < 0
                              ? KipuColores.gris
                              : _naranjaReunion,
                        ),
                    ],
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

/// Cita a la familia de un estudiante o llena el acta de la reunión.
Future<void> editarReunion(
  BuildContext context, {
  Anecdota? reunion,
  Estudiante? estudiante,
  int? cursoId,
  int? colegioId,
  String motivo = '',
}) async {
  final datos = reunion == null ? null : await db.leerDatosReunion(reunion.id);
  // Se propone el lugar de la última citación.
  final previas = reunion == null
      ? await db.verDatosReuniones().first
      : const <int, DatosReunion>{};
  final ids = previas.keys.toList()..sort();
  if (!context.mounted) return;
  final otra = await hojaDiario<(Estudiante, String)>(
    context,
    _EditorReunion(
      reunion: reunion,
      datos: datos,
      lugar: ids.isEmpty ? '' : previas[ids.last]!.lugar,
      motivo: motivo,
      estudiante: estudiante,
      cursoId: cursoId ?? estudiante?.cursoId,
      colegioId: colegioId,
    ),
  );
  // No asistió y se cita otra vez, con el mismo motivo.
  if (otra == null || !context.mounted) return;
  await editarReunion(context, estudiante: otra.$1, motivo: otra.$2);
}

class _EditorReunion extends StatefulWidget {
  final Anecdota? reunion;
  final DatosReunion? datos;
  final String lugar;
  final String motivo;
  final Estudiante? estudiante;
  final int? cursoId;
  final int? colegioId;
  const _EditorReunion({
    this.reunion,
    this.datos,
    this.lugar = '',
    this.motivo = '',
    this.estudiante,
    this.cursoId,
    this.colegioId,
  });

  @override
  State<_EditorReunion> createState() => _EditorReunionState();
}

class _EditorReunionState extends State<_EditorReunion> {
  static String get _hoy => claveFecha(DateTime.now());
  late int? _id = widget.reunion?.id;
  late int? _curso = widget.cursoId;
  late Estudiante? _est = widget.estudiante;
  late String _fecha =
      widget.reunion?.fecha ??
      claveFecha(DateTime.now().add(const Duration(days: 1)));
  late String? _hora = widget.datos?.hora;
  late EstadoReunion? _estado = widget.datos?.estado;
  late String? _seguimiento = widget.reunion?.seguimiento;
  late String? _seguimientoEnAgenda = widget.reunion?.seguimiento;
  late final _lugar = TextEditingController(
    text: widget.datos?.lugar ?? widget.lugar,
  );
  late final _apoderado = TextEditingController(
    text:
        widget.reunion?.apoderado ??
        (widget.estudiante == null ? '' : _apoderadoDe(widget.estudiante!)),
  );
  late final _motivo = TextEditingController(
    text: widget.reunion?.texto ?? widget.motivo,
  );
  late final _conversado = TextEditingController(
    text: widget.datos?.conversado,
  );
  late final _acuerdos = TextEditingController(text: widget.reunion?.acuerdos);

  /// 0 citación, 1 acta. Una citada que aún no llega abre en la citación.
  late int _hoja =
      widget.reunion == null ||
          (_estado == EstadoReunion.citada && _fecha.compareTo(_hoy) > 0)
      ? 0
      : 1;
  bool get _acta => _hoja == 1;
  late bool _vino = _estado != EstadoReunion.noAsistio;
  String? _error, _errorFecha;

  static String _apoderadoDe(Estudiante e) => [
    if ((e.apoderado ?? '').isNotEmpty) tituloNombre(e.apoderado!),
    if ((e.parentesco ?? '').isNotEmpty) '(${e.parentesco})',
  ].join(' ');

  @override
  void dispose() {
    for (final c in [_lugar, _apoderado, _motivo, _conversado, _acuerdos]) {
      c.dispose();
    }
    super.dispose();
  }

  String? _o(TextEditingController c) =>
      c.text.trim().isEmpty ? null : c.text.trim();

  /// Estado con que se guarda: el acta dice si vinieron; la citación deja
  /// como estaba una reunión que ya se hizo.
  EstadoReunion get _estadoFinal {
    if (_acta) return _vino ? EstadoReunion.hecha : EstadoReunion.noAsistio;
    final e = _estado;
    return e == null || _fecha.compareTo(_hoy) > 0 ? EstadoReunion.citada : e;
  }

  Future<bool> _guardar() async {
    final e = _est;
    setState(() {
      _error = e == null
          ? 'Elige el estudiante'
          : _motivo.text.trim().isEmpty
          ? 'Escribe el motivo'
          : null;
      _errorFecha = _acta && _fecha.compareTo(_hoy) > 0
          ? 'Pon la fecha en que se reunieron. Esta todavía no llega.'
          : null;
    });
    if (e == null || _error != null || _errorFecha != null) return false;
    final estado = _estadoFinal;
    _id = await db.guardarReunion(
      AnecdotasCompanion(
        id: _id == null ? const Value.absent() : Value(_id!),
        estudianteId: Value(e.id),
        fecha: Value(_fecha),
        tipo: const Value('neutro'),
        categoria: const Value('reunion'),
        texto: Value(_motivo.text.trim()),
        apoderado: Value(_o(_apoderado)),
        acuerdos: Value(_o(_acuerdos)),
        seguimiento: Value(_seguimiento),
      ),
      DatosReunion(
        estado: estado,
        hora: _hora,
        lugar: _lugar.text.trim(),
        conversado: _conversado.text.trim(),
      ),
      titulo: 'Citación: ${_nombre(e)}',
      cursoId: e.cursoId,
      detalle: [
        _motivo.text.trim(),
        if (_o(_lugar) != null) 'Lugar: ${_lugar.text.trim()}',
      ].join('\n'),
    );
    _estado = estado;
    // El seguimiento queda en la agenda con aviso ese día.
    final s = _seguimiento;
    if (s != null && s != _seguimientoEnAgenda) {
      _seguimientoEnAgenda = s;
      await db.guardarEvento(
        EventosCompanion.insert(
          fecha: s,
          titulo: 'Seguimiento: ${_nombre(e)}',
          tipo: const Value('reunion'),
          recordar: const Value(0),
          cursoId: Value(e.cursoId),
          detalle: Value(_o(_acuerdos)),
        ),
      );
      if (mounted) await asegurarPermiso(context);
    } else if (estado == EstadoReunion.citada && mounted) {
      await asegurarPermiso(context);
    }
    return true;
  }

  String _mensaje() {
    final e = _est!;
    final quien = _o(_apoderado);
    final alumno = tituloNombre(e.nombres).split(' ').first;
    final saludo = 'Buen día${quien == null ? '' : ', $quien'}.';
    if (!_acta) {
      return [
        saludo,
        'Le invito a una reunión para conversar sobre $alumno:',
        '• Día: ${fechaLarga(DateTime.parse(_fecha))}',
        if (_hora != null) '• Hora: ${horaBonita(_hora!)}',
        if (_o(_lugar) != null) '• Lugar: ${_lugar.text.trim()}',
        '• Motivo: ${_motivo.text.trim()}',
        '¿Me confirma si puede asistir? Gracias.',
      ].join('\n');
    }
    if (!_vino) {
      return [
        saludo,
        'El ${fechaCorta(_fecha)} le esperamos para conversar sobre $alumno y '
            'no pudo asistir. ¿Qué día le queda bien para reunirnos? Gracias.',
      ].join('\n');
    }
    return [
      saludo,
      'Le comparto los acuerdos de la reunión del ${fechaCorta(_fecha)} '
          'sobre $alumno:',
      for (final l in lineasAcuerdos(_acuerdos.text)) '• $l',
      if (_seguimiento != null)
        'Volveremos a conversar el ${fechaCorta(_seguimiento!)}.',
      'Gracias.',
    ].join('\n');
  }

  Future<void> _pdf() async {
    if (!await _guardar()) return;
    final e = _est!;
    final (curso, colegio) = await db.cursoYColegio(e.cursoId);
    final oficial = await db.leerOficiales(colegio.id);
    final docente = await db.leerAjuste('nombre') ?? '';
    final firma = await db.leerFirmaDocente();
    if (!mounted) return;
    final acta = _acta;
    final r = ReunionPdf(
      colegio: colegio.nombre,
      ugel: oficial.ugel,
      curso: curso.nombre,
      grado: '${curso.grado} ${curso.seccion} · ${curso.nivel}',
      estudiante: '${tituloNombre(e.apellidos)}, ${tituloNombre(e.nombres)}',
      apoderado: _o(_apoderado) ?? '',
      fecha: DateTime.parse(_fecha),
      hora: _hora,
      lugar: _lugar.text.trim(),
      motivo: _motivo.text.trim(),
      conversado: _conversado.text.trim(),
      acuerdos: lineasAcuerdos(_acuerdos.text),
      seguimiento: _seguimiento == null ? null : DateTime.parse(_seguimiento!),
      vino: _vino,
      docente: docente,
      firma: firma,
    );
    await descargarArchivo(
      context,
      nombre:
          '${acta ? 'Acta de reunión' : 'Citación'} ${_nombre(e)} '
          '${fechaCorta(_fecha)}',
      tipo: TipoArchivo.pdf,
      que: acta ? 'Acta' : 'Citación',
      crear: () => acta ? pdfActa(r) : pdfCitacion(r),
    );
  }

  Future<void> _elegirHora() async {
    final p = (_hora ?? '08:00').split(':');
    final t = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: int.parse(p[0]), minute: int.parse(p[1])),
    );
    if (t == null || !mounted) return;
    setState(
      () => _hora =
          '${t.hour.toString().padLeft(2, '0')}:'
          '${t.minute.toString().padLeft(2, '0')}',
    );
  }

  Widget _atajos(
    List<(String, String)> l,
    TextEditingController c,
    String Function(String actual, String texto) poner,
  ) => Padding(
    padding: const EdgeInsets.only(top: 8),
    child: Wrap(
      spacing: 6,
      runSpacing: 6,
      children: [
        for (final (boton, texto) in l)
          if (!c.text.contains(texto))
            ActionChip(
              label: Text(boton),
              labelStyle: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: KipuColores.tinta,
              ),
              backgroundColor: Color.lerp(_rosa, Colors.white, .9),
              side: BorderSide.none,
              onPressed: () => setState(() {
                c.text = poner(c.text, texto);
                _error = null;
              }),
            ),
      ],
    ),
  );

  Widget _campo(
    TextEditingController c,
    String etiqueta, {
    String? pista,
    bool largo = false,
    bool nombres = false,
    String? error,
  }) => TextField(
    controller: c,
    minLines: largo ? 2 : 1,
    maxLines: largo ? 6 : 1,
    textCapitalization: nombres
        ? TextCapitalization.words
        : TextCapitalization.sentences,
    decoration: InputDecoration(
      labelText: etiqueta,
      hintText: pista,
      errorText: error,
    ),
    // También refresca los atajos que ya están en el texto.
    onChanged: largo ? (_) => setState(() => _error = null) : null,
  );

  @override
  Widget build(BuildContext context) {
    final r = widget.reunion;
    final celular = _est?.telefono ?? '';
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        CabezaDiario(
          icono: KipuIcono.familia,
          color: _rosa,
          titulo: 'Reunión con la familia',
          subtitulo: widget.estudiante == null
              ? null
              : _nombre(widget.estudiante!),
        ),
        const SizedBox(height: 14),
        KipuSegmentos(
          const ['Citación', 'Acta'],
          _hoja,
          (i) => setState(() {
            _hoja = i;
            _error = _errorFecha = null;
            // Una reunión nueva que ya se hizo es de hoy, no de mañana.
            if (_id == null && i == 1 && _fecha.compareTo(_hoy) > 0) {
              _fecha = _hoy;
            }
          }),
        ),
        const SizedBox(height: 12),
        if (widget.estudiante == null)
          _ElegirEstudiante(
            cursoId: _curso,
            colegioId: widget.colegioId,
            estudianteId: _est?.id,
            onCurso: (v) => setState(() {
              _curso = v;
              _est = null;
            }),
            onEstudiante: (e) => setState(() {
              // El apoderado propuesto cambia con el estudiante.
              final antes = _est == null ? '' : _apoderadoDe(_est!);
              if (e != null && _apoderado.text.trim() == antes) {
                _apoderado.text = _apoderadoDe(e);
              }
              _est = e;
              _error = null;
            }),
          ),
        if (_acta) ...[
          const RotuloDiario('¿Vino la familia?'),
          ChipsDiario<bool>(
            opciones: const [(true, 'Sí, vino'), (false, 'No asistió')],
            valor: _vino,
            colorDe: (v) =>
                v ? const Color(0xFF0E7A5F) : const Color(0xFF6E6A80),
            onCambio: (v) => setState(() => _vino = v),
          ),
        ],
        const RotuloDiario('Fecha y hora'),
        BotonFecha(
          fecha: _fecha,
          onCambio: (f) => setState(() {
            _fecha = f ?? _fecha;
            _errorFecha = null;
          }),
        ),
        if (_errorFecha != null)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(
              _errorFecha!,
              style: const TextStyle(fontSize: 12.5, color: Color(0xFFC2334A)),
            ),
          ),
        const SizedBox(height: 8),
        OutlinedButton.icon(
          style: OutlinedButton.styleFrom(
            alignment: Alignment.centerLeft,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
          ),
          onPressed: _elegirHora,
          icon: KipuIcon(
            KipuIcono.horario,
            size: 18,
            color: KipuColores.morado,
          ),
          label: Text(
            _hora == null ? 'Elegir hora' : horaBonita(_hora!),
            style: TextStyle(
              color: _hora == null ? KipuColores.gris : KipuColores.tinta,
            ),
          ),
        ),
        const SizedBox(height: 12),
        if (!_acta) ...[
          _campo(_lugar, 'Lugar', pista: 'Sala de profesores, aula 3.° B…'),
          const SizedBox(height: 12),
        ],
        _campo(_apoderado, 'Con quién', nombres: true),
        const SizedBox(height: 12),
        _campo(_motivo, 'Motivo', largo: true, error: _error),
        if (!_acta) _atajos(motivosCitacion, _motivo, conMotivo),
        if (_acta && _vino) ...[
          const SizedBox(height: 12),
          _campo(
            _conversado,
            'Lo conversado',
            pista: 'Qué contó la familia y qué explicaste',
            largo: true,
          ),
          const SizedBox(height: 12),
          _campo(
            _acuerdos,
            'Acuerdos, uno por línea',
            pista: 'A qué se comprometió cada uno',
            largo: true,
          ),
          _atajos(
            acuerdosFrecuentes,
            _acuerdos,
            (t, x) => t.trim().isEmpty ? x : '${t.trimRight()}\n$x',
          ),
          const RotuloDiario('Seguimiento (te avisa ese día)'),
          BotonFecha(
            fecha: _seguimiento,
            vacio: 'Sin seguimiento',
            quitable: true,
            onCambio: (f) => setState(() => _seguimiento = f),
          ),
        ],
        if (!_acta)
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Text(
              _hora == null
                  ? 'Queda en tu agenda y te avisa ese día.'
                  : 'Queda en tu agenda y te avisa una hora antes.',
              style: const TextStyle(fontSize: 12.5, color: KipuColores.gris),
            ),
          ),
        const SizedBox(height: 16),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            _BotonReunion(
              KipuIcono.descargar,
              !_acta
                  ? 'Citación en PDF'
                  : _vino
                  ? 'Acta en PDF'
                  : 'Constancia en PDF',
              ColorAccion.pdf,
              _pdf,
            ),
            if (celular.isNotEmpty)
              _BotonReunion(
                KipuIcono.whatsapp,
                'WhatsApp',
                const Color(0xFF25A35A),
                () async {
                  if (!await _guardar()) return;
                  await _whatsapp(celular, _mensaje());
                },
              ),
            if (_acta && !_vino)
              _BotonReunion(
                KipuIcono.calendario,
                'Citar otra vez',
                _naranjaReunion,
                () async {
                  if (!await _guardar() || !context.mounted) return;
                  Navigator.pop(context, (_est!, _motivo.text.trim()));
                },
              ),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            if (r != null) ...[
              IconButton(
                tooltip: 'Borrar',
                onPressed: () async {
                  final si = await confirmar(
                    context,
                    '¿Borrar esta reunión?',
                    'Se borra la citación, el acta y su aviso en la agenda.',
                    accion: 'Borrar',
                  );
                  if (!si) return;
                  await db.borrarReunion(r.id);
                  if (context.mounted) Navigator.pop(context);
                },
                icon: const KipuIcon(
                  KipuIcono.borrar,
                  color: Color(0xFFC2334A),
                ),
              ),
              const SizedBox(width: 4),
            ],
            Expanded(
              child: FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: _rosa,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                ),
                onPressed: () async {
                  if (await _guardar() && context.mounted) {
                    Navigator.pop(context);
                  }
                },
                child: Text(_acta ? 'Guardar acta' : 'Guardar citación'),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

/// Acción de la reunión: fondo suave de su color con el ícono en cuadrito.
class _BotonReunion extends StatelessWidget {
  final KipuIcono icono;
  final String texto;
  final Color color;
  final VoidCallback onTap;
  const _BotonReunion(this.icono, this.texto, this.color, this.onTap);

  @override
  Widget build(BuildContext context) => Material(
    color: Color.lerp(color, Colors.white, .88),
    borderRadius: BorderRadius.circular(14),
    child: InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(8, 8, 14, 8),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Cuadrito(icono, color, tam: 28),
            const SizedBox(width: 9),
            Text(
              texto,
              style: TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w600,
                color: Color.lerp(color, Colors.black, .35),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
