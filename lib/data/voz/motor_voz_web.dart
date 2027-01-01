import 'dart:js_interop';
import 'dart:js_interop_unsafe';

import 'package:web/web.dart' as web;

import 'motor_voz.dart';

MotorVoz crearMotorVoz() => MotorVozWeb();

// Chrome, Edge y Safari solo lo tienen con este nombre.
@JS('webkitSpeechRecognition')
extension type _Reconocedor._(web.SpeechRecognition _)
    implements web.SpeechRecognition {
  external factory _Reconocedor();
}

/// El reconocimiento de voz del navegador (Chrome, Edge o Safari). No usa el
/// plugin de Android porque en Chrome del celular repite las palabras.
class MotorVozWeb implements MotorVoz {
  web.SpeechRecognition? _actual;

  @override
  Future<void> escuchar({
    required void Function(String texto) alOir,
    required void Function(FallaVoz? falla) alTerminar,
  }) async {
    if (!web.window.hasProperty('webkitSpeechRecognition'.toJS).toDart) {
      alTerminar(FallaVoz.noDisponible);
      return;
    }
    final r = _Reconocedor();
    _actual = r;
    FallaVoz? falla;
    // En Chrome de Android cada resultado ya trae lo anterior: se escucha
    // una frase por vez y vale solo el último.
    final android = web.window.navigator.userAgent.contains('Android');
    r
      ..lang = idiomaDictado
      ..continuous = !android
      ..interimResults = true
      ..onresult = ((web.SpeechRecognitionEvent e) {
        if (_actual != r) return;
        final l = e.results;
        alOir(
          [
            for (var i = android ? l.length - 1 : 0; i < l.length; i++)
              l.item(i).item(0).transcript.trim(),
          ].join(' '),
        );
      }).toJS
      ..onerror = ((web.SpeechRecognitionErrorEvent e) {
        falla = switch (e.error) {
          'no-speech' || 'aborted' => null,
          'not-allowed' || 'service-not-allowed' => FallaVoz.permiso,
          'network' => FallaVoz.red,
          'language-not-supported' => FallaVoz.idioma,
          'audio-capture' => FallaVoz.noDisponible,
          _ => FallaVoz.otra,
        };
      }).toJS
      ..onend = ((web.Event _) {
        if (_actual != r) return;
        _actual = null;
        alTerminar(falla);
      }).toJS;
    try {
      r.start();
    } catch (_) {
      if (_actual != r) return;
      _actual = null;
      alTerminar(FallaVoz.otra);
    }
  }

  @override
  void parar() => _actual?.stop();

  @override
  void cancelar() {
    final r = _actual;
    _actual = null;
    r?.abort();
  }
}
