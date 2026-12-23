import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show Uint8List;
import 'package:intl/intl.dart';

import '../data/colores_notas.dart';
import '../data/copias.dart';
import '../data/drive.dart';
import '../data/legal.dart' show correoContacto;
import '../data/local/copias_local.dart';
import '../data/recordatorios.dart';
import '../data/respaldo.dart';
import '../main.dart' show db;
import '../theme.dart';
import '../widgets/cuadrito.dart';
import '../widgets/kipu_icono.dart';

const _verde = Color(0xFF16A37F);
const _ambar = Color(0xFFE07B1F);
const _rojo = Color(0xFFC2334A);
const _azulDrive = Color(0xFF1A73E8);

String _fecha(DateTime d) {
  final hoy = DateUtils.dateOnly(DateTime.now());
  final dia = DateUtils.dateOnly(d);
  final hora = DateFormat('HH:mm').format(d);
  if (dia == hoy) return 'hoy, $hora';
  if (hoy.difference(dia).inDays == 1) return 'ayer, $hora';
  return '${DateFormat("d MMM yyyy", 'es_PE').format(d).replaceAll('.', '')}, $hora';
}

String _tamano(int b) => b < 1024 * 1024
    ? '${(b / 1024).ceil()} KB'
    : '${(b / 1024 / 1024).toStringAsFixed(1).replaceAll('.', ',')} MB';

/// Copias de seguridad y sincronización con Google Drive.
class PantallaCopias extends StatefulWidget {
  /// Hay carpeta de copias en este equipo (en la web no).
  final bool carpetaLocal;

  /// Se puede conectar Google Drive en este equipo.
  final bool conDrive;

  /// Los dos valores salen del equipo; solo las pruebas los cambian.
  PantallaCopias({super.key, bool? carpetaLocal, bool? conDrive})
    : carpetaLocal = carpetaLocal ?? hayCarpetaLocal,
      conDrive = conDrive ?? drive.disponible;

  @override
  State<PantallaCopias> createState() => _PantallaCopiasState();
}

class _PantallaCopiasState extends State<PantallaCopias> {
  List<ArchivoLocal> _locales = const [];

  /// Qué botón está trabajando con Google («conectar» o «ver»).
  String? _ocupado;

  bool get _carpeta => widget.carpetaLocal;

  @override
  void initState() {
    super.initState();
    _leerLocales();
    copias.revisarOtrosEquipos();
  }

  Future<void> _leerLocales() async {
    try {
      final l = await listarLocal();
      if (mounted) setState(() => _locales = l);
    } catch (_) {
      // Sin carpeta disponible: se muestra vacío.
    }
  }

  void _aviso(String t, {bool error = false}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(t), backgroundColor: error ? _rojo : null),
    );
  }

  Future<void> _crearAhora() async {
    final e = copias.estado.value;
    if (!_carpeta && e.cuentaDrive == null) {
      // Web sin Drive: la copia es el archivo que se descarga.
      await _descargar();
      return;
    }
    try {
      await copias.crear();
      await _leerLocales();
      final x = copias.estado.value;
      if (!mounted) return;
      if (x.error != null) {
        _aviso('No se pudo completar: ${x.error}', error: true);
      } else {
        _aviso(
          x.cuentaDrive != null &&
                  x.ultimaDrive != null &&
                  DateTime.now().difference(x.ultimaDrive!).inMinutes < 1
              ? 'Copia guardada en este equipo y en Google Drive.'
              : 'Copia guardada.',
        );
      }
    } on DriveSinPermiso {
      if (mounted)
        _aviso('Google pide confirmar de nuevo: toca «Crear copia ahora».');
    }
  }

  Future<void> _descargar({bool anonima = false}) async {
    try {
      final c = await db.crearCopia(
        dispositivo: copias.dispositivo,
        anonima: anonima,
      );
      final ruta = await FilePicker.saveFile(
        fileName: c.nombreArchivo,
        bytes: c.bytes,
        mimeType: 'application/octet-stream',
      );
      // En el celular, null es que canceló; en la web siempre es null.
      if (_carpeta && ruta == null) return;
      // En la web, descargar cuenta como copia hecha.
      if (!anonima && !_carpeta) await copias.anotarDescarga();
      if (mounted) {
        _aviso(
          anonima
              ? 'Copia anónima lista. Envíala a $correoContacto.'
              : _carpeta
              ? 'Copia guardada: ${c.nombreArchivo}'
              : 'Copia descargada. Búscala en tus Descargas.',
        );
      }
    } catch (e) {
      if (mounted) _aviso('No se pudo crear el archivo: $e', error: true);
    }
  }

  Future<void> _conectar() async {
    if (_ocupado != null) return;
    setState(() => _ocupado = 'conectar');
    try {
      await copias.conectarDrive();
      final x = copias.estado.value;
      if (!mounted) return;
      if (x.error != null || x.ultimaDrive == null) {
        _aviso(
          'Drive conectado, pero la copia no se subió. Toca «Crear copia ahora».',
          error: true,
        );
      } else {
        _aviso('Google Drive conectado. Ya se guardó la primera copia.');
      }
    } catch (e) {
      if (mounted) {
        _aviso(
          'No se pudo conectar con Google Drive. Inténtalo otra vez.',
          error: true,
        );
      }
    } finally {
      if (mounted) setState(() => _ocupado = null);
    }
  }

  Future<void> _desconectar() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('¿Desconectar Google Drive?'),
        content: const Text(
          'Las copias que ya están en tu Drive se quedan ahí. Kipu dejará de '
          'subir copias nuevas hasta que lo vuelvas a conectar.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Desconectar'),
          ),
        ],
      ),
    );
    if (ok == true) await copias.desconectarDrive();
  }

  /// Muestra qué trae la copia y pide confirmar antes de reemplazar todo.
  Future<void> _restaurar(
    Future<Uint8List> Function() leer, {
    String? origen,
  }) async {
    Uint8List bytes;
    InfoCopia info;
    try {
      bytes = await leer();
      info = db.leerInfo(bytes);
    } on CopiaInvalida catch (e) {
      if (mounted) _aviso(e.mensaje, error: true);
      return;
    } catch (e) {
      if (mounted) _aviso('No se pudo leer la copia: $e', error: true);
      return;
    }
    if (!mounted) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        icon: const KipuIcon(KipuIcono.refrescar, size: 34, color: _ambar),
        title: const Text('¿Restaurar esta copia?'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _Dato('Fecha', _fecha(info.fecha)),
            _Dato(
              'Hecha en',
              info.dispositivo.isEmpty ? '—' : info.dispositivo,
            ),
            _Dato(
              'Contiene',
              '${info.cursos} cursos · ${info.estudiantes} estudiantes',
            ),
            if (origen != null) _Dato('Desde', origen),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFFFFF4E5),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                info.anonima
                    ? 'Es una copia anónima de soporte: los nombres no son los '
                          'reales. Reemplazará todo lo de este equipo.'
                    : 'Reemplazará todo lo que hay en este equipo por lo de la '
                          'copia. ${_carpeta ? 'Antes guardaremos una copia de lo actual, por si acaso.' : 'Si quieres conservar lo actual, descarga antes una copia.'}',
                style: const TextStyle(fontSize: 13),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: _ambar),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Restaurar'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => const Center(child: CircularProgressIndicator()),
    );
    try {
      await copias.restaurar(bytes);
      // Lo que se lee una sola vez al abrir Kipu.
      estiloActual.value = estiloPorId(await db.leerAjuste('estilo'));
      coloresNotas.value = ColoresNotas.deTexto(
        await db.leerAjuste(claveColoresNotas),
      );
      await recordatorios.reprogramar(forzar: true);
      await _leerLocales();
      if (!mounted) return;
      Navigator.of(context, rootNavigator: true).pop();
      _aviso('Listo: se restauró la copia del ${_fecha(info.fecha)}.');
    } catch (e) {
      if (!mounted) return;
      Navigator.of(context, rootNavigator: true).pop();
      _aviso('No se pudo restaurar: $e', error: true);
    }
  }

  Future<void> _desdeArchivo() async {
    final f = await FilePicker.pickFile(type: FileType.any);
    if (f == null) return;
    await _restaurar(() => f.xFile.readAsBytes(), origen: f.xFile.name);
  }

  Future<void> _verDrive() async {
    if (_ocupado != null) return;
    setState(() => _ocupado = 'ver');
    List<ArchivoDrive> lista;
    try {
      lista = await drive.listar();
    } on DriveSinPermiso {
      if (mounted)
        _aviso('Google pide confirmar de nuevo: toca «Crear copia ahora».');
      return;
    } catch (e) {
      if (mounted) {
        _aviso('No se pudo abrir tu Drive. Revisa tu internet.', error: true);
      }
      return;
    } finally {
      if (mounted) setState(() => _ocupado = null);
    }
    if (!mounted) return;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => _ListaCopias(
        titulo: 'Copias en Google Drive',
        subtitulo: 'Carpeta «$nombreCarpetaDrive» de tu Drive',
        filas: [
          for (final f in lista)
            (
              f.nombre,
              '${_fecha(f.fecha)} · ${f.dispositivo == copias.dispositivo ? 'este equipo' : f.dispositivo} · ${_tamano(f.tamano)}',
              () {
                Navigator.pop(ctx);
                _restaurar(() => drive.descargar(f.id), origen: 'Google Drive');
              },
            ),
        ],
      ),
    );
  }

  Future<void> _verLocales() async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => _ListaCopias(
        titulo: 'Copias en este equipo',
        subtitulo: 'Se borran si desinstalas Kipu.',
        filas: [
          for (final f in _locales)
            (
              f.nombre,
              '${_fecha(f.fecha)} · ${_tamano(f.tamano)}',
              () {
                Navigator.pop(ctx);
                _restaurar(() => leerLocal(f.ruta), origen: 'este equipo');
              },
            ),
        ],
      ),
    );
  }

  Future<void> _ajustes() => showModalBottomSheet<void>(
    context: context,
    backgroundColor: Colors.white,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    isScrollControlled: true,
    builder: (_) => const _AjustesCopias(),
  );

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<EstadoCopias>(
    valueListenable: copias.estado,
    builder: (context, e, _) => ValueListenableBuilder<AjustesCopias>(
      valueListenable: copias.ajustes,
      builder: (context, a, _) {
        // En la web sin Drive no hay dónde guardar sola la copia: se descarga.
        final soloDescarga = !_carpeta && e.cuentaDrive == null;
        return Scaffold(
          appBar: AppBar(
            title: const Text('Sincronizar'),
            actions: [
              if (!soloDescarga)
                _BotonBarra(
                  tooltip: 'Ajustes de las copias',
                  icono: KipuIcono.engranaje,
                  onTap: _ajustes,
                ),
              const SizedBox(width: 14),
            ],
          ),
          floatingActionButton: FloatingActionButton.extended(
            onPressed: e.trabajando ? null : _crearAhora,
            icon: e.trabajando
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.4,
                      color: Colors.white,
                    ),
                  )
                : KipuIcon(
                    soloDescarga ? KipuIcono.descargar : KipuIcono.copia,
                    color: Colors.white,
                  ),
            label: Text(
              e.trabajando
                  ? 'Guardando…'
                  : soloDescarga
                  ? 'Descargar copia'
                  : 'Crear copia ahora',
            ),
          ),
          body: LayoutBuilder(
            builder: (context, c) => _cuerpo(e, a, soloDescarga, c.maxWidth),
          ),
        );
      },
    ),
  );

  Widget _cuerpo(
    EstadoCopias e,
    AjustesCopias a,
    bool soloDescarga,
    double ancho,
  ) {
    final dos = ancho >= 900;
    final otra = e.otraMasNueva;
    final lugares = [
      _Drive(
        e,
        disponible: widget.conDrive,
        ocupado: _ocupado,
        onConectar: _conectar,
        onDesconectar: _desconectar,
        onVer: _verDrive,
      ),
      const SizedBox(height: 12),
      _Equipo(
        carpetaLocal: _carpeta,
        conDrive: widget.conDrive,
        conectado: e.cuentaDrive != null,
        locales: _locales,
        onVer: _verLocales,
      ),
    ];
    final archivos = _Grupo([
      // Sin carpeta ni Drive ya lo hace el botón de abajo.
      if (!soloDescarga)
        _Boton(
          icono: KipuIcono.descargar,
          color: ColorAccion.copiar,
          texto: 'Descargar una copia',
          detalle: 'Un archivo .kipu para tu USB, tu correo o para pasarlo a otro equipo.',
          onTap: _descargar,
        ),
      _Boton(
        icono: KipuIcono.refrescar,
        color: ColorAccion.mover,
        texto: 'Restaurar desde un archivo',
        detalle: 'Abre una copia .kipu y reemplaza los datos de este equipo.',
        onTap: _desdeArchivo,
      ),
      _Boton(
        icono: KipuIcono.candado,
        color: ColorAccion.agregar,
        texto: 'Copia anónima para soporte',
        detalle:
            'Sin nombres, DNI, teléfonos, fotos ni anotaciones: para enviarla '
            'si algo falla, sin exponer a tus estudiantes.',
        onTap: () => _descargar(anonima: true),
      ),
    ]);
    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: dos ? 1080 : 760),
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 110),
          children: [
            if (otra != null)
              _OtraMasNueva(
                otra,
                onRestaurar: () => _restaurar(
                  () => drive.descargar(otra.id),
                  origen: 'Google Drive · ${otra.dispositivo}',
                ),
                onIgnorar: copias.ignorarOtra,
              ),
            _Estado(
              e,
              a,
              carpetaLocal: _carpeta,
              conDrive: widget.conDrive,
              conAutomatica: !soloDescarga,
            ),
            const SizedBox(height: 12),
            if (dos)
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: Column(children: lugares)),
                  const SizedBox(width: 12),
                  Expanded(child: archivos),
                ],
              )
            else ...[
              ...lugares,
              const SizedBox(height: 12),
              archivos,
            ],
          ],
        ),
      ),
    );
  }
}

/// Botón cuadrado blanco de la barra de arriba.
class _BotonBarra extends StatelessWidget {
  final String tooltip;
  final KipuIcono icono;
  final VoidCallback onTap;
  const _BotonBarra({
    required this.tooltip,
    required this.icono,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) => Tooltip(
    message: tooltip,
    child: Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(13),
      child: InkWell(
        borderRadius: BorderRadius.circular(13),
        onTap: onTap,
        child: SizedBox(
          width: 40,
          height: 40,
          child: Center(
            child: KipuIcon(icono, size: 19, color: KipuColores.tinta),
          ),
        ),
      ),
    ),
  );
}

/// Botón con el fondo suave de su color.
class _BotonSuave extends StatelessWidget {
  final KipuIcono icono;
  final String texto;
  final Color color;
  final bool cargando;
  final VoidCallback? onTap;
  const _BotonSuave(
    this.icono,
    this.texto,
    this.color,
    this.onTap, {
    this.cargando = false,
  });

  @override
  Widget build(BuildContext context) => Material(
    color: Color.lerp(color, Colors.white, .88),
    borderRadius: BorderRadius.circular(12),
    child: InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (cargando)
              SizedBox(
                width: 17,
                height: 17,
                child: CircularProgressIndicator(
                  strokeWidth: 2.2,
                  color: color,
                ),
              )
            else
              KipuIcon(icono, size: 17, color: color),
            const SizedBox(width: 8),
            Text(
              texto,
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: color,
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

class _Dato extends StatelessWidget {
  final String a;
  final String b;
  const _Dato(this.a, this.b);

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 2),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 80,
          child: Text(a, style: const TextStyle(color: KipuColores.gris)),
        ),
        Expanded(
          child: Text(b, style: const TextStyle(fontWeight: FontWeight.w600)),
        ),
      ],
    ),
  );
}

class _Tarjeta extends StatelessWidget {
  final Widget child;
  final Color? borde;
  const _Tarjeta({required this.child, this.borde});

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(22),
      border: borde == null ? null : Border.all(color: borde!, width: 1.4),
    ),
    child: child,
  );
}

/// Arriba: si los datos están protegidos y la copia automática.
class _Estado extends StatelessWidget {
  final EstadoCopias e;
  final AjustesCopias a;
  final bool carpetaLocal;
  final bool conDrive;

  /// Muestra el interruptor de la copia automática.
  final bool conAutomatica;
  const _Estado(
    this.e,
    this.a, {
    required this.carpetaLocal,
    required this.conDrive,
    required this.conAutomatica,
  });

  @override
  Widget build(BuildContext context) {
    final (color, titulo, detalle) = e.protegido
        ? (
            _verde,
            'Tus datos están protegidos',
            'Última copia en Google Drive: ${_fecha(e.ultimaDrive!)}',
          )
        : e.ultima != null
        ? (
            _ambar,
            e.cuentaDrive != null
                ? 'Falta subir la copia a Drive'
                : carpetaLocal
                ? 'Tu copia está solo en este equipo'
                : 'Tu última copia fue ${_fecha(e.ultima!)}',
            e.cuentaDrive != null
                ? 'Última copia: ${_fecha(e.ultima!)}. Toca «Crear copia ahora».'
                : !carpetaLocal
                ? 'Guarda bien el archivo que descargaste y baja otro cuando '
                      'agregues notas o asistencia.'
                : 'Última copia: ${_fecha(e.ultima!)}. '
                      '${conDrive ? 'Conecta Google Drive' : 'Descarga una copia y guárdala aparte'} '
                      'para no perder nada si se malogra el equipo.',
          )
        : (
            _rojo,
            'Todavía no hay copias',
            carpetaLocal
                ? 'Toca «Crear copia ahora»${conDrive ? ' o conecta Google Drive' : ''}.'
                : 'Tus datos viven solo en este navegador: si borras sus datos '
                      'se pierden. ${conDrive ? 'Conecta Google Drive o descarga' : 'Descarga'} '
                      'una copia.',
          );
    final frec = switch (a.frecuencia) {
      Frecuencia.cambios => 'Unos minutos después de cada cambio',
      Frecuencia.diaria => 'Una vez al día',
      Frecuencia.semanal => 'Una vez a la semana',
    };
    return _Tarjeta(
      borde: Color.lerp(color, Colors.white, .6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Cuadrito(
                e.protegido ? KipuIcono.check : KipuIcono.aviso,
                color,
                tam: 44,
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      titulo,
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                        color: color,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      detalle,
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
          if (e.driveEspera && e.cuentaDrive != null) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFFFFF4E5),
                borderRadius: BorderRadius.circular(14),
              ),
              child: const Text(
                'Hay cambios sin subir a Drive. Google pide confirmar de nuevo: '
                'toca «Crear copia ahora».',
                style: TextStyle(fontSize: 13),
              ),
            ),
          ],
          if (e.error != null) ...[
            const SizedBox(height: 10),
            Text(
              'La última copia falló: ${e.error}',
              style: const TextStyle(fontSize: 12.5, color: _rojo),
            ),
          ],
          if (conAutomatica) ...[
            const Divider(height: 26, color: Color(0xFFEDEDF3)),
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Copia automática',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      Text(
                        a.automatica
                            ? '$frec · conserva las ${a.conservar} más recientes'
                            : 'Apagada: solo cuando tocas el botón',
                        style: const TextStyle(
                          fontSize: 12.5,
                          color: KipuColores.gris,
                        ),
                      ),
                    ],
                  ),
                ),
                Switch(
                  value: a.automatica,
                  onChanged: (v) =>
                      copias.cambiarAjustes(a.copiar(automatica: v)),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _OtraMasNueva extends StatelessWidget {
  final ArchivoDrive f;
  final VoidCallback onRestaurar;
  final VoidCallback onIgnorar;
  const _OtraMasNueva(
    this.f, {
    required this.onRestaurar,
    required this.onIgnorar,
  });

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: _Tarjeta(
      borde: _azulDrive,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Cuadrito(KipuIcono.celular, _azulDrive, tam: 44),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Hay una copia más nueva de otro equipo',
                      style: TextStyle(
                        fontSize: 15.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      '${f.dispositivo} · ${_fecha(f.fecha)} · ${f.estudiantes} estudiantes',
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
          const SizedBox(height: 8),
          const Text(
            '¿Trabajaste en otro celular o computadora? Restaura esa copia '
            'para tener aquí lo mismo. Ojo: reemplaza lo de este equipo.',
            style: TextStyle(fontSize: 13),
          ),
          const SizedBox(height: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              TextButton(onPressed: onIgnorar, child: const Text('Ahora no')),
              const SizedBox(width: 8),
              FilledButton(
                style: FilledButton.styleFrom(backgroundColor: _azulDrive),
                onPressed: onRestaurar,
                child: const Text('Ver y restaurar'),
              ),
            ],
          ),
        ],
      ),
    ),
  );
}

class _Drive extends StatelessWidget {
  final EstadoCopias e;
  final bool disponible;

  /// Qué botón está esperando a Google.
  final String? ocupado;
  final VoidCallback onConectar;
  final VoidCallback onDesconectar;
  final VoidCallback onVer;
  const _Drive(
    this.e, {
    required this.disponible,
    required this.ocupado,
    required this.onConectar,
    required this.onDesconectar,
    required this.onVer,
  });

  @override
  Widget build(BuildContext context) {
    final conectado = e.cuentaDrive != null;
    return _Tarjeta(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Cuadrito(KipuIcono.copia, _azulDrive, tam: 44),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Google Drive',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      !disponible
                          ? 'Muy pronto en este equipo'
                          : conectado
                          ? e.cuentaDrive!
                          : 'No conectado',
                      style: const TextStyle(
                        fontSize: 13,
                        color: KipuColores.gris,
                      ),
                    ),
                  ],
                ),
              ),
              if (disponible && !conectado)
                FilledButton(
                  style: FilledButton.styleFrom(backgroundColor: _azulDrive),
                  onPressed: ocupado == null ? onConectar : null,
                  child: Text(
                    ocupado == 'conectar' ? 'Conectando…' : 'Conectar',
                  ),
                ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            conectado
                ? 'Las copias se guardan en la carpeta «$nombreCarpetaDrive» de tu '
                      'Drive. Kipu solo puede ver los archivos que él mismo crea.'
                      '${e.ultimaDrive == null ? '' : ' Última: ${_fecha(e.ultimaDrive!)}.'}'
                : 'Guarda tus copias en tu propio Google Drive: si pierdes o cambias '
                      'de celular, entras con la misma cuenta y recuperas todo. '
                      'Kipu solo puede ver los archivos que él mismo crea.',
            style: const TextStyle(fontSize: 13),
          ),
          if (conectado) ...[
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                _BotonSuave(
                  KipuIcono.copia,
                  'Ver copias',
                  _azulDrive,
                  ocupado == null ? onVer : null,
                  cargando: ocupado == 'ver',
                ),
                _BotonSuave(
                  KipuIcono.salir,
                  'Desconectar',
                  ColorAccion.borrar,
                  onDesconectar,
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _Equipo extends StatelessWidget {
  final bool carpetaLocal;
  final bool conDrive;
  final bool conectado;
  final List<ArchivoLocal> locales;
  final VoidCallback onVer;
  const _Equipo({
    required this.carpetaLocal,
    required this.conDrive,
    required this.conectado,
    required this.locales,
    required this.onVer,
  });

  @override
  Widget build(BuildContext context) {
    if (!carpetaLocal) {
      return _Tarjeta(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Cuadrito(KipuIcono.aviso, _ambar, tam: 44),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Este navegador',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'En la web tus datos se guardan dentro del navegador. Si '
                    'borras los «datos de sitios» o entras desde otro '
                    'navegador, no estarán: '
                    '${conectado ? 'recupéralos de tu Drive con «Ver copias».' : '${conDrive ? 'conecta Google Drive o descarga' : 'descarga'} una copia de vez en cuando.'}',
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
      );
    }
    final total = locales.fold<int>(0, (s, f) => s + f.tamano);
    Widget dato(String v, String t) => Expanded(
      child: Column(
        children: [
          Text(
            v,
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
          ),
          Text(
            t.toUpperCase(),
            style: const TextStyle(
              fontSize: 11,
              letterSpacing: .6,
              color: KipuColores.gris,
            ),
          ),
        ],
      ),
    );
    return _Tarjeta(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Cuadrito(KipuIcono.celular, KipuColores.morado, tam: 44),
              const SizedBox(width: 14),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Este equipo',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      'Estas copias se borran si desinstalas Kipu.',
                      style: TextStyle(fontSize: 13, color: KipuColores.gris),
                    ),
                  ],
                ),
              ),
              if (locales.isNotEmpty)
                _BotonSuave(
                  KipuIcono.copia,
                  'Ver copias',
                  KipuColores.morado,
                  onVer,
                ),
            ],
          ),
          if (locales.isNotEmpty) ...[
            const SizedBox(height: 14),
            Row(
              children: [
                dato('${locales.length}', 'copias'),
                dato(_tamano(total), 'ocupado'),
                dato(
                  DateFormat(
                    'd MMM HH:mm',
                    'es_PE',
                  ).format(locales.first.fecha).replaceAll('.', ''),
                  'última',
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

/// Opciones en una sola tarjeta blanca, separadas por una línea.
class _Grupo extends StatelessWidget {
  final List<Widget> filas;
  const _Grupo(this.filas);

  @override
  Widget build(BuildContext context) => Material(
    color: Colors.white,
    borderRadius: BorderRadius.circular(22),
    clipBehavior: Clip.antiAlias,
    child: Column(
      children: [
        for (final (i, f) in filas.indexed) ...[
          if (i > 0)
            const Divider(
              height: 1,
              thickness: 1,
              indent: 70,
              color: Color(0xFFEDEDF3),
            ),
          f,
        ],
      ],
    ),
  );
}

class _Boton extends StatelessWidget {
  final KipuIcono icono;
  final Color color;
  final String texto;
  final String detalle;
  final VoidCallback onTap;
  const _Boton({
    required this.icono,
    required this.color,
    required this.texto,
    required this.detalle,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) => InkWell(
    onTap: onTap,
    child: Padding(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      child: Row(
        children: [
          Cuadrito(icono, color, tam: 40),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  texto,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                Text(
                  detalle,
                  style: const TextStyle(
                    fontSize: 12.5,
                    color: KipuColores.gris,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          const KipuIcon(KipuIcono.derecha, size: 16, color: KipuColores.gris),
        ],
      ),
    ),
  );
}

class _ListaCopias extends StatelessWidget {
  final String titulo;
  final String subtitulo;
  final List<(String, String, VoidCallback)> filas;
  const _ListaCopias({
    required this.titulo,
    required this.subtitulo,
    required this.filas,
  });

  @override
  Widget build(BuildContext context) => SafeArea(
    child: ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * .75,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(22, 20, 22, 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  titulo,
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Text(
                  subtitulo,
                  style: const TextStyle(fontSize: 13, color: KipuColores.gris),
                ),
              ],
            ),
          ),
          if (filas.isEmpty)
            const Padding(
              padding: EdgeInsets.all(30),
              child: Text(
                'Todavía no hay copias.',
                textAlign: TextAlign.center,
                style: TextStyle(color: KipuColores.gris),
              ),
            ),
          Flexible(
            child: ListView(
              shrinkWrap: true,
              padding: const EdgeInsets.fromLTRB(10, 0, 10, 16),
              children: [
                for (final (n, d, tap) in filas)
                  ListTile(
                    leading: const Cuadrito(
                      KipuIcono.copia,
                      _azulDrive,
                      tam: 36,
                    ),
                    onTap: tap,
                    title: Text(
                      n,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    subtitle: Text(d),
                    trailing: _BotonSuave(
                      KipuIcono.refrescar,
                      'Restaurar',
                      _ambar,
                      tap,
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}

class _AjustesCopias extends StatelessWidget {
  const _AjustesCopias();

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<AjustesCopias>(
    valueListenable: copias.ajustes,
    builder: (context, a, _) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(22, 20, 22, 20),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'Ajustes de las copias',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 14),
              const Text(
                'Frecuencia',
                style: TextStyle(fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final (f, t) in const [
                    (Frecuencia.cambios, 'Después de cada cambio'),
                    (Frecuencia.diaria, 'Diaria'),
                    (Frecuencia.semanal, 'Semanal'),
                  ])
                    ChoiceChip(
                      showCheckmark: false,
                      label: Text(t),
                      selected: a.frecuencia == f,
                      onSelected: (_) =>
                          copias.cambiarAjustes(a.copiar(frecuencia: f)),
                    ),
                ],
              ),
              const SizedBox(height: 16),
              const Text(
                'Copias a conservar',
                style: TextStyle(fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: 6,
                children: [
                  for (final n in const [5, 10, 20, 30])
                    ChoiceChip(
                      showCheckmark: false,
                      label: Text('$n'),
                      selected: a.conservar == n,
                      onSelected: (_) =>
                          copias.cambiarAjustes(a.copiar(conservar: n)),
                    ),
                ],
              ),
              const SizedBox(height: 8),
              if (copias.estado.value.cuentaDrive != null)
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text(
                    'Mantener todas las copias en Google Drive',
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
                  ),
                  subtitle: const Text(
                    'No se borra ninguna; ocupa más espacio en tu Drive.',
                    style: TextStyle(fontSize: 12.5, color: KipuColores.gris),
                  ),
                  value: a.todasEnDrive,
                  onChanged: (v) =>
                      copias.cambiarAjustes(a.copiar(todasEnDrive: v)),
                ),
              const SizedBox(height: 4),
              Text(
                'Nombre de este equipo en las copias: ${copias.dispositivo}',
                style: const TextStyle(fontSize: 12.5, color: KipuColores.gris),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
