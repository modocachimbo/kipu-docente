import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';

import 'database.dart';

/// Cuenta del docente y su plan.
///
/// Por ahora todo se guarda en este dispositivo (en Ajustes). El inicio con
/// Google y Facebook y los cobros por Google Play se conectarán más adelante;
/// entonces estas mismas claves se llenarán desde el servidor.
const claveCuenta = 'cuenta';
const claveSesion = 'sesion';
const clavePlan = 'plan';

/// Versión de los Términos y la Política de privacidad que aceptó el docente.
const claveLegal = 'legal_aceptado';
const versionLegal = '2026-12-25';

/// Cobros con Google Play. Mientras sea false, Kipu es gratis: no se piden
/// planes ni hay prueba de 7 días, y se esconden las pantallas de compra.
const cobrosActivos = false;

/// Precios en soles.
const precioMensual = 15;
const precioAnual = 120;
const diasPrueba = 7;

class Cuenta {
  /// 'correo', 'google', 'facebook' o 'demo' (cuenta de prueba).
  final String proveedor;
  final String nombre;
  final String correo;
  final DateTime creada;
  final String? sal;
  final String? claveHash;

  /// Pregunta para recuperar la contraseña y su respuesta («sal:hash»).
  final String? pregunta;
  final String? respuesta;

  const Cuenta({
    required this.proveedor,
    required this.nombre,
    required this.correo,
    required this.creada,
    this.sal,
    this.claveHash,
    this.pregunta,
    this.respuesta,
  });

  bool get tieneClave => claveHash != null;
  bool get tienePregunta => pregunta != null && respuesta != null;

  Cuenta copiar({
    String? sal,
    String? claveHash,
    String? pregunta,
    String? respuesta,
  }) => Cuenta(
    proveedor: proveedor,
    nombre: nombre,
    correo: correo,
    creada: creada,
    sal: sal ?? this.sal,
    claveHash: claveHash ?? this.claveHash,
    pregunta: pregunta ?? this.pregunta,
    respuesta: respuesta ?? this.respuesta,
  );

  String get nombreProveedor => switch (proveedor) {
    'google' => 'Google',
    'facebook' => 'Facebook',
    'demo' => 'la cuenta de prueba',
    _ => 'tu correo',
  };

  Map<String, dynamic> aJson() => {
    'proveedor': proveedor,
    'nombre': nombre,
    'correo': correo,
    'creada': creada.toIso8601String(),
    if (sal != null) 'sal': sal,
    if (claveHash != null) 'clave': claveHash,
    if (pregunta != null) 'pregunta': pregunta,
    if (respuesta != null) 'respuesta': respuesta,
  };

  static Cuenta? deTexto(String? s) {
    if (s == null || s.isEmpty) return null;
    try {
      final m = jsonDecode(s) as Map<String, dynamic>;
      return Cuenta(
        proveedor: m['proveedor'] as String? ?? 'correo',
        nombre: m['nombre'] as String? ?? '',
        correo: m['correo'] as String? ?? '',
        creada:
            DateTime.tryParse(m['creada'] as String? ?? '') ?? DateTime.now(),
        sal: m['sal'] as String?,
        claveHash: m['clave'] as String?,
        pregunta: m['pregunta'] as String?,
        respuesta: m['respuesta'] as String?,
      );
    } catch (_) {
      return null;
    }
  }
}

class Plan {
  /// 'prueba', 'mensual' o 'anual'.
  final String tipo;
  final DateTime inicio;

  const Plan(this.tipo, this.inicio);

  bool get esPrueba => tipo == 'prueba';

  String get nombre => switch (tipo) {
    'anual' => 'Plan anual',
    'mensual' => 'Plan mensual',
    _ => 'Prueba gratis',
  };

  int get diasTotales => switch (tipo) {
    'anual' => 365,
    'mensual' => 30,
    _ => diasPrueba,
  };

  DateTime get fin => DateTime(
    inicio.year,
    inicio.month,
    inicio.day,
  ).add(Duration(days: diasTotales));

  int diasRestantes([DateTime? hoy]) {
    final h = hoy ?? DateTime.now();
    final d = fin.difference(DateTime(h.year, h.month, h.day)).inDays;
    return d.clamp(0, diasTotales);
  }

  bool vencido([DateTime? hoy]) => diasRestantes(hoy) == 0;

  String aTexto() =>
      jsonEncode({'tipo': tipo, 'inicio': inicio.toIso8601String()});

  static Plan? deTexto(String? s) {
    if (s == null || s.isEmpty) return null;
    try {
      final m = jsonDecode(s) as Map<String, dynamic>;
      final inicio = DateTime.tryParse(m['inicio'] as String? ?? '');
      if (inicio == null) return null;
      return Plan(m['tipo'] as String? ?? 'prueba', inicio);
    } catch (_) {
      return null;
    }
  }
}

String _hash(String sal, String clave) =>
    sha256.convert(utf8.encode('$sal:$clave')).toString();

String _nuevaSal() {
  final r = Random.secure();
  return base64Url.encode(List.generate(16, (_) => r.nextInt(256)));
}

const _claveFallos = 'recuperar_fallos';
const _maxFallos = 5;
const _esperaFallos = Duration(minutes: 15);

/// Preguntas para recuperar la contraseña.
const preguntasClave = [
  '¿Cómo se llamaba tu primera mascota?',
  '¿Cuál es el nombre de tu mejor amigo de la infancia?',
  '¿En qué ciudad se conocieron tus padres?',
  '¿Cómo se llamaba tu profesor favorito?',
  '¿Cuál era tu apodo de niño?',
];

/// «  Peluchín » y «peluchin» valen igual.
String normalizarRespuesta(String r) {
  const de = 'áéíóúü', a = 'aeiouu';
  var t = r.trim().toLowerCase().replaceAll(RegExp(r'\s+'), ' ');
  for (var i = 0; i < de.length; i++) {
    t = t.replaceAll(de[i], a[i]);
  }
  return t;
}

String normalizarCorreo(String c) => c.trim().toLowerCase();

bool correoValido(String c) =>
    RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(c.trim());

extension CuentaDb on KipuDb {
  Stream<Cuenta?> verCuenta() => verAjuste(claveCuenta).map(Cuenta.deTexto);
  Future<Cuenta?> leerCuenta() async =>
      Cuenta.deTexto(await leerAjuste(claveCuenta));

  Stream<bool> verSesion() => verAjuste(claveSesion).map((v) => v == '1');

  Stream<Plan?> verPlan() => verAjuste(clavePlan).map(Plan.deTexto);

  Future<void> _abrirSesion() async {
    await guardarAjuste(claveSesion, '1');
    await guardarAjuste(claveLegal, versionLegal);
  }

  /// Crea la cuenta con correo en este dispositivo. Devuelve un mensaje de
  /// error o null si todo salió bien.
  Future<String?> crearCuentaCorreo({
    String nombre = '',
    required String correo,
    required String clave,
  }) async {
    var existente = await leerCuenta();
    // Quien solo miraba con la cuenta de prueba empieza su propia cuenta.
    if (existente?.proveedor == 'demo') {
      await _soltarDemo();
      existente = null;
    }
    final c = normalizarCorreo(correo);
    if (existente != null && existente.correo != c) {
      return 'En este equipo ya hay una cuenta con ${existente.correo}. '
          'Inicia sesión con ella.';
    }
    // Crear la cuenta otra vez cambiaba la contraseña con solo saber el
    // correo: para eso está «¿Olvidaste tu contraseña?».
    if (existente != null) {
      return existente.tieneClave
          ? 'Ya tienes una cuenta con este correo. Toca «Iniciar sesión».'
          : _entraCon(existente);
    }
    final sal = _nuevaSal();
    final cuenta = Cuenta(
      proveedor: 'correo',
      nombre: nombre.trim(),
      correo: c,
      creada: DateTime.now(),
      sal: sal,
      claveHash: _hash(sal, clave),
    );
    await guardarAjuste(claveCuenta, jsonEncode(cuenta.aJson()));
    await _abrirSesion();
    return null;
  }

  Future<String?> iniciarSesionCorreo(String correo, String clave) async {
    final cuenta = await leerCuenta();
    if (cuenta == null) {
      return 'No hay ninguna cuenta en este equipo. Crea tu cuenta primero.';
    }
    if (cuenta.correo != normalizarCorreo(correo)) {
      return 'El correo o la contraseña no coinciden.';
    }
    if (!cuenta.tieneClave) return _entraCon(cuenta);
    if (!claveCorrecta(cuenta, clave)) {
      return 'El correo o la contraseña no coinciden.';
    }
    await _abrirSesion();
    return null;
  }

  String _entraCon(Cuenta c) => c.proveedor == 'demo'
      ? 'Aquí solo está la cuenta de prueba. Crea tu cuenta primero.'
      : 'Esta cuenta no tiene contraseña: entra con '
            '${c.proveedor == 'facebook' ? 'Facebook' : 'Google'}.';

  /// Deja de usar la cuenta de prueba. Los datos que haya se quedan, pero el
  /// perfil de ejemplo se borra para que el docente escriba el suyo.
  Future<void> _soltarDemo() =>
      (delete(ajustes)..where(
            (a) => a.clave.isIn(const [
              claveCuenta,
              clavePlan,
              'nombre',
              'genero',
              'lugar',
            ]),
          ))
          .go();

  bool claveCorrecta(Cuenta c, String clave) =>
      c.sal != null && c.claveHash == _hash(c.sal!, clave);

  Future<void> _ponerClave(Cuenta c, String nueva) async {
    final sal = _nuevaSal();
    final con = c.copiar(sal: sal, claveHash: _hash(sal, nueva));
    await guardarAjuste(claveCuenta, jsonEncode(con.aJson()));
  }

  /// Cambia la contraseña con la sesión abierta. Pide la actual, salvo que la
  /// cuenta entre con Google o Facebook. Devuelve el error o null.
  Future<String?> cambiarClave({
    required String actual,
    required String nueva,
  }) async {
    final c = await leerCuenta();
    if (c == null) return 'No hay ninguna cuenta en este equipo.';
    if (pideClaveActual(c) && !claveCorrecta(c, actual)) {
      return 'La contraseña actual no es correcta.';
    }
    await _ponerClave(c, nueva);
    return null;
  }

  /// Quien acaba de entrar con Google o Facebook ya demostró que es su correo.
  bool pideClaveActual(Cuenta c) => c.tieneClave && c.proveedor == 'correo';

  Future<void> guardarPregunta(String pregunta, String respuesta) async {
    final c = await leerCuenta();
    if (c == null) return;
    final sal = _nuevaSal();
    final con = c.copiar(
      pregunta: pregunta,
      respuesta: '$sal:${_hash(sal, normalizarRespuesta(respuesta))}',
    );
    await guardarAjuste(claveCuenta, jsonEncode(con.aJson()));
  }

  /// Pone una contraseña nueva si la respuesta es correcta y abre la sesión.
  /// Con [_maxFallos] respuestas malas hay que esperar [_esperaFallos].
  Future<String?> recuperarClave({
    required String respuesta,
    required String nueva,
    DateTime? ahora,
  }) async {
    final t = ahora ?? DateTime.now();
    final c = await leerCuenta();
    if (c == null || !c.tienePregunta) {
      return 'Esta cuenta no tiene pregunta para recuperar la contraseña.';
    }
    final partes = (await leerAjuste(_claveFallos) ?? '').split('|');
    var fallos = int.tryParse(partes.first) ?? 0;
    final ultimo = partes.length > 1 ? DateTime.tryParse(partes[1]) : null;
    if (ultimo != null && t.difference(ultimo).abs() >= _esperaFallos) {
      fallos = 0;
    }
    if (fallos >= _maxFallos) {
      final faltan = _esperaFallos - t.difference(ultimo!).abs();
      final min = (faltan.inSeconds / 60).ceil();
      return 'Demasiados intentos. Vuelve a probar en '
          '$min ${min == 1 ? 'minuto' : 'minutos'}.';
    }
    final corte = c.respuesta!.indexOf(':');
    final sal = c.respuesta!.substring(0, corte);
    if (_hash(sal, normalizarRespuesta(respuesta)) !=
        c.respuesta!.substring(corte + 1)) {
      await guardarAjuste(_claveFallos, '${fallos + 1}|${t.toIso8601String()}');
      return 'La respuesta no es correcta.';
    }
    await (delete(ajustes)..where((a) => a.clave.equals(_claveFallos))).go();
    await _ponerClave(c, nueva);
    await _abrirSesion();
    return null;
  }

  /// Entra con una cuenta de Google o Facebook. Si en este equipo ya hay una
  /// cuenta con otro correo, no la reemplaza y devuelve el error.
  Future<String?> entrarConProveedor({
    required String proveedor,
    required String correo,
    String nombre = '',
  }) async {
    final c = normalizarCorreo(correo);
    var existente = await leerCuenta();
    if (existente?.proveedor == 'demo') {
      await _soltarDemo();
      existente = null;
    }
    if (existente != null && existente.correo != c) {
      return 'En este equipo ya hay una cuenta con ${existente.correo}. '
          'Entra con ella.';
    }
    final cuenta = Cuenta(
      proveedor: proveedor,
      nombre: nombre.trim().isNotEmpty
          ? nombre.trim()
          : existente?.nombre ?? '',
      correo: c,
      creada: existente?.creada ?? DateTime.now(),
      // Si ya tenía contraseña, la conserva para poder entrar también así.
      sal: existente?.correo == c ? existente?.sal : null,
      claveHash: existente?.correo == c ? existente?.claveHash : null,
      pregunta: existente?.pregunta,
      respuesta: existente?.respuesta,
    );
    await guardarAjuste(claveCuenta, jsonEncode(cuenta.aJson()));
    await _abrirSesion();
    return null;
  }

  Future<void> cerrarSesion() =>
      (delete(ajustes)..where((a) => a.clave.equals(claveSesion))).go();

  Future<void> empezarPlan(String tipo) =>
      guardarAjuste(clavePlan, Plan(tipo, DateTime.now()).aTexto());

  /// Entra con una cuenta de prueba ya llena con datos de ejemplo, para
  /// revisar Kipu (y para los revisores de Google Play) sin registrarse.
  Future<void> entrarConCuentaDePrueba(
    Future<void> Function() cargarEjemplo,
  ) async {
    await cargarEjemplo();
    final cuenta = Cuenta(
      proveedor: 'demo',
      nombre: 'Javier Rojas',
      correo: 'prueba@kipu.app',
      creada: DateTime.now(),
    );
    await guardarAjuste(claveCuenta, jsonEncode(cuenta.aJson()));
    await guardarAjuste('genero', 'profesor');
    await guardarAjuste('lugar', 'Huacho, Perú');
    await guardarAjuste('nombre', 'Javier Rojas');
    await empezarPlan('prueba');
    await _abrirSesion();
  }

  /// Datos del perfil del docente. El personaje sale del sexo elegido.
  Future<void> guardarPerfil({
    required String nombre,
    required String genero,
    required String lugar,
    DateTime? cumple,
    String celular = '',
  }) async {
    await guardarAjuste('genero', genero);
    await guardarAjuste('lugar', lugar.trim());
    await guardarAjuste('celular', celular.trim());
    await guardarAjuste(
      'cumple',
      cumple == null ? '' : cumple.toIso8601String().substring(0, 10),
    );
    // El nombre va al final: al guardarlo se pasa del perfil al Dashboard.
    await guardarAjuste('nombre', nombre.trim());
  }

  /// Datos profesionales del docente (opcionales): salen en los PDF.
  Future<void> guardarProfesional({
    required String especialidad,
    required String nivel,
    required String dni,
    required String experiencia,
  }) async {
    await guardarAjuste('especialidad', especialidad.trim());
    await guardarAjuste('nivel', nivel.trim());
    await guardarAjuste('dni', dni.trim());
    await guardarAjuste('experiencia', experiencia.trim());
  }

  /// Firma del docente como PNG; null la quita.
  Future<void> guardarFirma(Uint8List? png) =>
      guardarAjuste('firma', png == null ? '' : base64Encode(png));

  Stream<Uint8List?> verFirma() => verAjuste('firma').map(_firmaDe);

  /// Firma, nombre y DNI para el pie de firmas de los PDF.
  Future<FirmaDocente> leerFirmaDocente() async => FirmaDocente(
    imagen: _firmaDe(await leerAjuste('firma')),
    dni: await leerAjuste('dni') ?? '',
    nombre: await leerAjuste('nombre_firma') ?? '',
    cargo: await leerAjuste('cargo_firma') ?? '',
  );

  /// Pie de firma: nombre con título («Lic. Lucía Ramos Flores»), cargo
  /// («Profesora», «Directora»…) y DNI (el mismo de Datos profesionales).
  Future<void> guardarPieFirma({
    required String nombre,
    required String cargo,
    required String dni,
  }) async {
    await guardarAjuste('nombre_firma', nombre.trim());
    await guardarAjuste('cargo_firma', cargo.trim());
    await guardarAjuste('dni', dni.replaceAll(RegExp(r'\D'), ''));
  }

  /// Todo lo del pie de firma junto, para la vista previa de Mi perfil.
  Stream<Map<String, String>> verPieFirma() {
    const claves = ['nombre', 'nombre_firma', 'cargo_firma', 'dni', 'genero'];
    return (select(ajustes)..where((a) => a.clave.isIn(claves))).watch().map(
      (l) => {for (final a in l) a.clave: a.valor},
    );
  }

  /// Borra la cuenta y todos los datos de este dispositivo.
  Future<void> borrarCuenta() => transaction(() async {
    await borrarTodo();
    await delete(ajustes).go();
  });
}

Uint8List? _firmaDe(String? v) {
  if (v == null || v.isEmpty) return null;
  try {
    return base64Decode(v);
  } catch (_) {
    return null;
  }
}

/// Lo que va sobre la línea de firma del docente en los PDF.
class FirmaDocente {
  final Uint8List? imagen;
  final String dni;

  /// Nombre bajo la firma tal como lo escribió el docente; vacío = el de
  /// su perfil.
  final String nombre;

  /// Cargo bajo el nombre («Profesora», «Director»…); vacío = el de siempre.
  final String cargo;
  const FirmaDocente({
    this.imagen,
    this.dni = '',
    this.nombre = '',
    this.cargo = '',
  });

  /// El cargo bajo el nombre, o [porDefecto] si no lo escribió.
  String rol(String porDefecto) =>
      cargo.trim().isNotEmpty ? cargo.trim() : porDefecto;

  /// El nombre que va bajo la línea de firma.
  String pie(String docente) =>
      nombre.trim().isNotEmpty ? nombre.trim() : docente.trim();
}
