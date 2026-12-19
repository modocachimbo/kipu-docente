import 'dart:async';

import 'package:flutter/material.dart';

import '../data/cneb.dart';
import '../data/evaluacion_db.dart';
import '../data/instrumentos.dart';
import '../main.dart';
import '../theme.dart';
import '../widgets/cuadrito.dart';
import '../widgets/kipu_icono.dart';
import '../widgets/ventana.dart';
import 'evaluacion.dart' show PantallaEvaluacion, VistaInstrumento, iconoDe;

// Color de cada nivel en sus pestañas.
const _colorNivel = {
  'Inicial': Color(0xFFFF6B9A),
  'Primaria': Color(0xFF3B8FE0),
  'Secundaria': Color(0xFF7B61FF),
};

// Un color por área, para reconocerlas de un vistazo.
const _coloresArea = [
  Color(0xFF4F5BD5),
  Color(0xFF12A58C),
  Color(0xFFF39C12),
  Color(0xFFE5566B),
  Color(0xFF3B8FE0),
  Color(0xFF7B61FF),
  Color(0xFFFF6B4A),
  Color(0xFF1D9A5B),
  Color(0xFFC13BD9),
  Color(0xFF14AEEF),
];

Color _colorArea(String area) {
  final i = ordenAreas.indexOf(area);
  return _coloresArea[(i < 0 ? area.length : i) % _coloresArea.length];
}

/// Configuración académica › Competencias y criterios: las competencias del
/// CNEB por nivel y área, con los criterios que usan los instrumentos que
/// trae Kipu.
class PantallaCompetencias extends StatefulWidget {
  final String curriculo;
  const PantallaCompetencias({super.key, required this.curriculo});

  @override
  State<PantallaCompetencias> createState() => _PantallaCompetenciasState();
}

class _PantallaCompetenciasState extends State<PantallaCompetencias> {
  String _nivel = 'Primaria';
  final _buscar = TextEditingController();

  /// Ids de los instrumentos de Kipu que ya están en Mi biblioteca.
  Set<String> _agregados = const {};
  StreamSubscription<Set<String>>? _sub;

  @override
  void initState() {
    super.initState();
    _sub = Stream.fromFuture(db.prepararBiblioteca())
        .asyncExpand((_) => db.verBiblioteca())
        .map((l) => {for (final i in l) i.origen})
        .listen((v) => setState(() => _agregados = v));
    // Empieza en el nivel donde enseña el docente (de Mi perfil).
    db.leerAjuste('nivel').then((n) {
      if (mounted && n != null && nivelesEducativos.contains(n)) {
        setState(() => _nivel = n);
      }
    });
  }

  @override
  void dispose() {
    _sub?.cancel();
    _buscar.dispose();
    super.dispose();
  }

  /// Competencias del nivel agrupadas por área, en el orden de [ordenAreas].
  List<(String, List<Competencia>)> get _grupos {
    final q = _buscar.text.trim().toLowerCase();
    final porArea = <String, List<Competencia>>{};
    for (final c in competenciasCneb) {
      final area = c.areas[_nivel];
      if (area == null) continue;
      if (q.isNotEmpty &&
          !c.nombre.toLowerCase().contains(q) &&
          !area.toLowerCase().contains(q)) {
        continue;
      }
      porArea.putIfAbsent(area, () => []).add(c);
    }
    final areas = porArea.keys.toList()
      ..sort((a, b) {
        int i(String x) {
          final p = ordenAreas.indexOf(x);
          return p < 0 ? ordenAreas.length : p;
        }

        return i(a).compareTo(i(b));
      });
    return [for (final a in areas) (a, porArea[a]!)];
  }

  @override
  Widget build(BuildContext context) {
    final grupos = _grupos;
    final total = grupos.fold(0, (n, g) => n + g.$2.length);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Competencias y criterios'),
        actions: [
          _BotonInstrumentos(
            compacto: MediaQuery.sizeOf(context).width < 600,
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const PantallaEvaluacion()),
            ),
          ),
          const SizedBox(width: 12),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 32),
        children: [
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 900),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'Del ${widget.curriculo}. Los criterios son los que usan '
                    'las rúbricas y listas de cotejo que vienen en Kipu.',
                    style: const TextStyle(color: KipuColores.gris),
                  ),
                  const SizedBox(height: 14),
                  _PestanasNivel(
                    actual: _nivel,
                    onCambio: (n) => setState(() => _nivel = n),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _buscar,
                    onChanged: (_) => setState(() {}),
                    decoration: InputDecoration(
                      hintText: 'Buscar competencia o área',
                      prefixIcon: const Padding(
                        padding: EdgeInsets.all(12),
                        child: KipuIcon(
                          KipuIcono.buscar,
                          size: 20,
                          color: KipuColores.gris,
                        ),
                      ),
                      filled: true,
                      fillColor: Colors.white,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: BorderSide.none,
                      ),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(2, 8, 0, 4),
                    child: Text(
                      total == 1 ? '1 competencia' : '$total competencias',
                      style: const TextStyle(
                        fontSize: 12.5,
                        color: KipuColores.gris,
                      ),
                    ),
                  ),
                  if (grupos.isEmpty)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 40),
                      child: Text(
                        'No hay competencias con ese nombre.',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: KipuColores.gris),
                      ),
                    ),
                  for (final (area, comps) in grupos) ...[
                    Padding(
                      padding: const EdgeInsets.fromLTRB(2, 16, 0, 8),
                      child: Text(
                        area.toUpperCase(),
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 1,
                          color: KipuColores.gris,
                        ),
                      ),
                    ),
                    for (final c in comps)
                      _TarjetaCompetencia(
                        c,
                        _nivel,
                        color: _colorArea(area),
                        agregados: _agregados,
                      ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _TarjetaCompetencia extends StatelessWidget {
  final Competencia c;
  final String nivel;
  final Color color;
  final Set<String> agregados;
  const _TarjetaCompetencia(
    this.c,
    this.nivel, {
    required this.color,
    required this.agregados,
  });

  @override
  Widget build(BuildContext context) {
    final datos = criteriosCneb(c.id, nivel);
    // Instrumentos que trae Kipu para esta competencia y nivel.
    final instrumentos = [
      for (final i in coleccionCneb)
        if (i.competencias.contains(c.id) && i.niveles.contains(nivel)) i,
    ];
    final tinta = Color.lerp(color, Colors.black, .4)!;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        clipBehavior: Clip.antiAlias,
        child: Theme(
          data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
          child: ExpansionTile(
            key: PageStorageKey('comp-${c.id}-$nivel'),
            tilePadding: const EdgeInsets.fromLTRB(14, 4, 12, 4),
            childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            leading: Cuadrito(
              c.transversal ? KipuIcono.estrella : KipuIcono.diana,
              color,
              tam: 38,
            ),
            title: Text(
              c.nombre,
              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
            ),
            subtitle: Text(
              [
                datos == null
                    ? 'Sin criterios sugeridos para $nivel'
                    : '${datos.$2.length} criterios',
                if (instrumentos.isNotEmpty)
                  instrumentos.length == 1
                      ? '1 instrumento listo'
                      : '${instrumentos.length} instrumentos listos',
              ].join(' · '),
              style: const TextStyle(fontSize: 12.5, color: KipuColores.gris),
            ),
            expandedCrossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (datos == null)
                const Text(
                  'Puedes crear tus propios instrumentos para esta '
                  'competencia en Evaluación.',
                  style: TextStyle(color: KipuColores.gris),
                )
              else ...[
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: Color.lerp(color, Colors.white, .88),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    'Evidencia sugerida: ${datos.$1}',
                    style: TextStyle(fontSize: 13, color: tinta),
                  ),
                ),
                const SizedBox(height: 10),
                for (final (i, cr) in datos.$2.indexed)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          width: 24,
                          height: 24,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            gradient: degradadoSeccion(color),
                            borderRadius: BorderRadius.circular(7),
                          ),
                          child: Text(
                            '${i + 1}',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                cr.criterio,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                'Logrado: ${cr.logro}.',
                                style: const TextStyle(
                                  fontSize: 13,
                                  height: 1.35,
                                  color: KipuColores.tinta,
                                ),
                              ),
                              Text(
                                'Destacado: además, ${cr.destacado}.',
                                style: const TextStyle(
                                  fontSize: 13,
                                  height: 1.35,
                                  color: KipuColores.gris,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
              if (instrumentos.isNotEmpty) ...[
                const Padding(
                  padding: EdgeInsets.fromLTRB(0, 16, 0, 8),
                  child: Text(
                    'INSTRUMENTOS LISTOS',
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 1,
                      color: KipuColores.gris,
                    ),
                  ),
                ),
                for (final ins in instrumentos)
                  _FilaInstrumento(ins, agregado: agregados.contains(ins.id)),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

// Color de cada tipo de instrumento.
Color _colorTipo(TipoInstrumento t) => switch (t) {
  TipoInstrumento.rubrica => const Color(0xFF4F5BD5),
  TipoInstrumento.cotejo => const Color(0xFF12A58C),
  TipoInstrumento.escala => const Color(0xFFF39C12),
  TipoInstrumento.prueba => const Color(0xFFE5566B),
};

/// Un instrumento de Kipu: se ve con un toque y se agrega a Mi biblioteca.
class _FilaInstrumento extends StatelessWidget {
  final Instrumento ins;
  final bool agregado;
  const _FilaInstrumento(this.ins, {required this.agregado});

  Future<void> _ver(BuildContext context) async {
    final agregar = await ventanaCentrada<bool>(
      context: context,
      ancho: 760,
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            VistaInstrumento(ins),
            const SizedBox(height: 16),
            Wrap(
              alignment: WrapAlignment.end,
              spacing: 10,
              runSpacing: 10,
              children: [
                OutlinedButton(
                  onPressed: () => Navigator.pop(ctx),
                  child: const Text('Cerrar'),
                ),
                FilledButton(
                  onPressed: agregado ? null : () => Navigator.pop(ctx, true),
                  child: Text(
                    agregado
                        ? 'Ya está en tu biblioteca'
                        : 'Agregar a mi biblioteca',
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
    if (agregar != true) return;
    await db.guardarInstrumento(duplicar(ins, ejemplo: true));
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('«${ins.nombre}» está en Mi biblioteca (Sin carpeta)'),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final color = _colorTipo(ins.tipo);
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Material(
        color: const Color(0xFFF7F7FB),
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: () => _ver(context),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(10, 8, 12, 8),
            child: Row(
              children: [
                Cuadrito(iconoDe(ins.tipo), color, tam: 30),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        ins.nombre,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      Text(
                        ins.tipo.nombre,
                        style: const TextStyle(
                          fontSize: 12,
                          color: KipuColores.gris,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: agregado
                        ? const Color(0xFFDCF5EC)
                        : Color.lerp(color, Colors.white, .86),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    agregado ? 'En tu biblioteca' : 'Ver',
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: agregado
                          ? const Color(0xFF0E7A5F)
                          : Color.lerp(color, Colors.black, .3),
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

/// Inicial, Primaria y Secundaria: cada pestaña con su color.
class _PestanasNivel extends StatelessWidget {
  final String actual;
  final ValueChanged<String> onCambio;
  const _PestanasNivel({required this.actual, required this.onCambio});

  @override
  Widget build(BuildContext context) => Align(
    alignment: Alignment.centerLeft,
    child: Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(30),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final n in nivelesEducativos)
            Material(
              color: n == actual ? _colorNivel[n] : Colors.transparent,
              borderRadius: BorderRadius.circular(30),
              child: InkWell(
                borderRadius: BorderRadius.circular(30),
                onTap: () => onCambio(n),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    vertical: 9,
                    horizontal: 16,
                  ),
                  child: Text(
                    n,
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                      color: n == actual ? Colors.white : KipuColores.tinta,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    ),
  );
}

/// Botón «Instrumentos» de la barra: fondo suave y cuadrito de color; en
/// celular, solo el cuadro blanco con el ícono.
class _BotonInstrumentos extends StatelessWidget {
  final bool compacto;
  final VoidCallback onTap;
  const _BotonInstrumentos({required this.compacto, required this.onTap});

  static const _color = Color(0xFFFF5E3A);

  @override
  Widget build(BuildContext context) => Tooltip(
    message: 'Mis instrumentos de evaluación',
    child: Material(
      color: compacto ? Colors.white : Color.lerp(_color, Colors.white, .88),
      borderRadius: BorderRadius.circular(13),
      child: InkWell(
        borderRadius: BorderRadius.circular(13),
        onTap: onTap,
        child: compacto
            ? const SizedBox(
                width: 40,
                height: 40,
                child: Center(
                  child: KipuIcon(KipuIcono.rubrica, size: 20, color: _color),
                ),
              )
            : Padding(
                padding: const EdgeInsets.fromLTRB(6, 6, 14, 6),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Cuadrito(KipuIcono.rubrica, _color, tam: 28),
                    const SizedBox(width: 8),
                    Text(
                      'Instrumentos',
                      style: TextStyle(
                        fontWeight: FontWeight.w600,
                        color: Color.lerp(_color, Colors.black, .3),
                      ),
                    ),
                  ],
                ),
              ),
      ),
    ),
  );
}
