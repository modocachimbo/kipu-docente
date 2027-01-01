import 'package:flutter/services.dart';
import 'package:speech_to_text/speech_to_text.dart';

import 'motor_voz.dart';

MotorVoz crearMotorVoz() => MotorVozMovil();

/// El reconocimiento de voz del propio celular.
class MotorVozMovil implements MotorVoz {
  final _voz = SpeechToText();

  /// Cambia en cada rato: lo que llega de uno anterior se ignora.
  int _turno = 0;

  @override
  Future<void> escuchar({
    required void Function(String texto) alOir,
    required void Function(FallaVoz? falla) alTerminar,
  }) async {
    final turno = ++_turno;
    void fin([FallaVoz? f]) {
      if (turno != _turno) return;
      _turno++;
      alTerminar(f);
    }

    try {
      // Sin audífonos Bluetooth, para no pedir otro permiso más.
      final listo = await _voz.initialize(
        options: [SpeechToText.androidNoBluetooth],
      );
      if (turno != _turno) return;
      if (!listo) {
        fin(
          await _voz.hasPermission ? FallaVoz.noDisponible : FallaVoz.permiso,
        );
        return;
      }
      _voz.errorListener = (e) => fin(_falla(e.errorMsg));
      _voz.statusListener = (s) {
        if (s == SpeechToText.doneStatus) fin();
      };
      await _voz.listen(
        onResult: (r) {
          if (turno == _turno) alOir(r.recognizedWords);
        },
        listenOptions: SpeechListenOptions(
          listenMode: ListenMode.dictation,
          localeId: idiomaDictado,
          pauseFor: const Duration(seconds: 4),
        ),
      );
    } on PlatformException catch (e) {
      fin(
        e.code == 'recognizerNotAvailable'
            ? FallaVoz.noDisponible
            : FallaVoz.otra,
      );
    } on MissingPluginException {
      fin(FallaVoz.noDisponible);
    } on ListenFailedException {
      fin(FallaVoz.otra);
    }
  }

  @override
  void parar() => _voz.stop();

  @override
  void cancelar() {
    _turno++;
    _voz.cancel();
  }

  static FallaVoz? _falla(String codigo) => switch (codigo) {
    // Nadie habló, o no se entendió: no es una falla.
    'error_no_match' || 'error_speech_timeout' => null,
    // El rato anterior todavía se estaba cerrando: se vuelve a intentar.
    'error_busy' || 'error_client' => null,
    'error_permission' => FallaVoz.permiso,
    'error_network' ||
    'error_network_timeout' ||
    'error_server' ||
    'error_server_disconnected' => FallaVoz.red,
    'error_language_not_supported' ||
    'error_language_unavailable' => FallaVoz.idioma,
    _ => FallaVoz.otra,
  };
}
