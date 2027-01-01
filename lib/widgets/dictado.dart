import 'dart:async';
import 'dart:math' show max;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';

import '../data/dictado.dart';
import '../data/voz/motor_voz.dart';
import '../data/voz/motor_voz_movil.dart'
    if (dart.library.js_interop) '../data/voz/motor_voz_web.dart';
import '../main.dart' show db;
import '../theme.dart';
import 'kipu_icono.dart';
import 'ventana.dart';

/// Quién escucha. Las pruebas ponen uno de mentira.
MotorVoz motorVoz = crearMotorVoz();

/// Ajuste: ya leyó cómo funciona el micrófono.
const claveAvisoDictado = 'dictado_aviso';

const _rojo = Color(0xFFE5484D);

enum _Paso { quieto, preparando, escuchando, cerrando }

/// Botón «Dictar» de un cuadro de texto. Lo que se dice va apareciendo en
/// [campo], donde está el cursor. Sigue escuchando entre pausas hasta que se
/// toca «Terminar», se escribe a mano o nadie habla por un rato.
///
/// Si [campo] pasa a ser de otra persona, cambia también la `key`, para que
/// el dictado no siga en el texto equivocado.
class Dictado extends StatefulWidget {
  final TextEditingController campo;
  final Color color;

  /// Máximo de letras del cuadro.
  final int? maximo;

  /// Como el `onChanged` del cuadro, que no se entera de lo dictado.
  final VoidCallback? alCambiar;

  /// Solo el ícono; los avisos salen en una ventana.
  final bool compacto;

  const Dictado({
    super.key,
    required this.campo,
    required this.color,
    this.maximo,
    this.alCambiar,
    this.compacto = false,
  });

  @override
  State<Dictado> createState() => _DictadoState();
}

class _DictadoState extends State<Dictado> with SingleTickerProviderStateMixin {
  /// Solo hay un micrófono: al dictar en otro cuadro, este se detiene.
  static _DictadoState? _activo;

  late final _pulso = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  );
  late final AppLifecycleListener _ciclo;

  _Paso _paso = _Paso.quieto;
  String? _aviso;

  // Lo que había a cada lado del cursor, lo ya dicho y lo que se está oyendo.
  String _antes = '', _despues = '', _dicho = '', _oyendo = '';
  String _puesto = '';
  int _vacios = 0;
  Timer? _espera;

  bool get _prendido => _paso != _Paso.quieto;

  @override
  void initState() {
    super.initState();
    // Con la app en segundo plano el micrófono se apaga.
    _ciclo = AppLifecycleListener(onHide: _cortar);
  }

  @override
  void dispose() {
    _soltar();
    _ciclo.dispose();
    _pulso.dispose();
    super.dispose();
  }

  void _soltar() {
    _espera?.cancel();
    if (_activo != this) return;
    _activo = null;
    widget.campo.removeListener(_cambioAMano);
    motorVoz.cancelar();
  }

  /// Apaga el micrófono. Lo dictado ya está en el cuadro.
  void _cortar([String? aviso]) {
    if (!_prendido) return;
    _soltar();
    _pulso.stop();
    if (!mounted) return;
    setState(() {
      _paso = _Paso.quieto;
      _aviso = widget.compacto ? null : aviso;
    });
    if (aviso != null && widget.compacto) _ventana(aviso);
  }

  void _ventana(String texto) => showDialog<void>(
    context: context,
    builder: (ctx) => DialogoKipu(
      icono: KipuIcono.microfono,
      color: widget.color,
      titulo: 'Dictar',
      contenido: Text(texto),
      acciones: [
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: widget.color),
          onPressed: () => Navigator.pop(ctx),
          child: const Text('Entendido'),
        ),
      ],
    ),
  );

  Future<void> _tocar() async {
    if (_paso == _Paso.cerrando) return;
    if (_prendido) return _terminar();
    if (await db.leerAjuste(claveAvisoDictado) == null) {
      if (!mounted) return;
      final si = await preguntar(
        context,
        icono: KipuIcono.microfono,
        color: widget.color,
        titulo: 'Dictar con tu voz',
        texto:
            'Kipu usará el micrófono solo mientras dictas. '
            '${kIsWeb ? 'Tu navegador' : 'Tu celular'} convierte tu voz en '
            'texto, y para eso puede enviarla a su servicio de voz (por '
            'ejemplo, el de Google). Kipu no graba ni guarda el audio.\n\n'
            'Puedes decir «coma», «punto» y «punto aparte».',
        accion: 'Empezar',
        cancelar: 'Ahora no',
      );
      if (si != true) return;
      await db.guardarAjuste(claveAvisoDictado, '1');
    }
    if (!mounted || _prendido) return;
    _activo?._cortar();
    _activo = this;
    final t = widget.campo.text, c = widget.campo.selection;
    final ini = c.isValid ? c.start : t.length;
    _antes = t.substring(0, ini);
    _despues = t.substring(c.isValid ? c.end : t.length);
    _dicho = _oyendo = '';
    _vacios = 0;
    _puesto = t;
    widget.campo.addListener(_cambioAMano);
    setState(() {
      _paso = _Paso.preparando;
      _aviso = null;
    });
    if (!MediaQuery.disableAnimationsOf(context)) {
      _pulso.repeat(reverse: true);
    }
    _escuchar();
  }

  void _escuchar() {
    motorVoz.escuchar(
      alOir: (t) {
        if (_activo != this) return;
        _oyendo = t;
        _escribir();
      },
      alTerminar: (f) {
        if (_activo == this) _finDelRato(f);
      },
    );
    if (_paso == _Paso.preparando) setState(() => _paso = _Paso.escuchando);
  }

  void _finDelRato(FallaVoz? falla) {
    final hubo = _oyendo.trim().isNotEmpty;
    _dicho = '$_dicho $_oyendo'.trim();
    _oyendo = '';
    if (falla != null) return _cortar(_textoFalla(falla));
    if (_paso == _Paso.cerrando) return _cortar();
    _vacios = hubo ? 0 : _vacios + 1;
    if (_vacios >= 2) {
      return _cortar(
        _dicho.isEmpty
            ? 'No te escuché. Acércate al micrófono y prueba '
                  'otra vez.'
            : null,
      );
    }
    // Una pausa no corta el dictado: se vuelve a escuchar.
    _espera = Timer(const Duration(milliseconds: 250), _escuchar);
  }

  void _terminar() {
    setState(() => _paso = _Paso.cerrando);
    _pulso.stop();
    // Si estaba entre dos ratos, no hay nada que esperar.
    if (_espera?.isActive ?? false) return _cortar();
    motorVoz.parar();
    _espera = Timer(const Duration(milliseconds: 2500), _cortar);
  }

  void _escribir() {
    var (texto, cursor) = unirDictado(_antes, '$_dicho $_oyendo', _despues);
    final tope = widget.maximo;
    final lleno = tope != null && texto.length > tope;
    if (lleno) {
      // Se recorta lo dictado, no lo que ya estaba escrito después.
      final sobra = texto.length - tope;
      final corte = max(_antes.length, cursor - sobra);
      texto = '${texto.substring(0, corte)}${texto.substring(cursor)}';
      cursor = corte;
    }
    _puesto = texto;
    widget.campo.value = TextEditingValue(
      text: texto,
      selection: TextSelection.collapsed(offset: cursor),
    );
    widget.alCambiar?.call();
    if (lleno) _cortar('Llegaste al máximo de $tope letras.');
  }

  /// Si escribe a mano o elige un modelo, manda eso y el dictado se detiene.
  void _cambioAMano() {
    if (widget.campo.text != _puesto) _cortar();
  }

  static String _textoFalla(FallaVoz f) => switch (f) {
    FallaVoz.permiso =>
      kIsWeb
          ? 'El micrófono está bloqueado. Permítelo en el candado que está '
                'junto a la dirección de la página.'
          : 'Kipu no tiene permiso para usar el micrófono. Actívalo en los '
                'ajustes del celular › Aplicaciones › Kipu Docente.',
    FallaVoz.red =>
      'No se pudo conectar con el servicio de voz. Revisa tu internet y '
          'prueba otra vez.',
    FallaVoz.idioma => 'El servicio de voz no tiene el español instalado.',
    FallaVoz.noDisponible =>
      kIsWeb
          ? 'Aquí no se puede dictar. Abre Kipu en Chrome o Edge y revisa que '
                'haya un micrófono conectado.'
          : 'Este celular no tiene servicio de voz. Instala o activa la app '
                'de Google.',
    FallaVoz.otra => 'El dictado se cortó. Prueba otra vez.',
  };

  @override
  Widget build(BuildContext context) {
    final oye = _paso == _Paso.preparando || _paso == _Paso.escuchando;
    final color = _prendido ? _rojo : widget.color;
    if (widget.compacto) {
      return IconButton(
        tooltip: _prendido ? 'Terminar de dictar' : 'Dictar',
        onPressed: _tocar,
        style: _prendido
            ? IconButton.styleFrom(
                backgroundColor: Color.lerp(_rojo, Colors.white, .84),
              )
            : null,
        icon: KipuIcon(KipuIcono.microfono, size: 19, color: color),
      );
    }
    final aviso = _aviso;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Material(
              color: _prendido ? _rojo : Color.lerp(color, Colors.white, .88),
              borderRadius: BorderRadius.circular(12),
              child: InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: _tocar,
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 9,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      KipuIcon(
                        KipuIcono.microfono,
                        size: 18,
                        color: _prendido ? Colors.white : color,
                      ),
                      const SizedBox(width: 7),
                      Text(
                        _prendido ? 'Terminar' : 'Dictar',
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                          color: _prendido ? Colors.white : color,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            if (_prendido) ...[
              const SizedBox(width: 12),
              FadeTransition(
                opacity: _pulso.drive(Tween(begin: 1, end: .25)),
                child: Container(
                  width: 9,
                  height: 9,
                  decoration: const BoxDecoration(
                    color: _rojo,
                    shape: BoxShape.circle,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Semantics(
                  liveRegion: true,
                  child: Text(
                    oye ? 'Te escucho, habla con calma' : 'Terminando…',
                    style: const TextStyle(
                      fontSize: 13,
                      color: KipuColores.gris,
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
        if (aviso != null) AvisoError(aviso),
      ],
    );
  }
}
