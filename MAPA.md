# MAPA de Kipu Docente

App Flutter (Android y web) para docentes. Los datos están en el dispositivo (Drift/SQLite).
Paquete Android: `pe.kipu.kipu`. Para una tarea, busca aquí el archivo, luego usa `grep -n` y lee solo el trozo que necesitas.
`lib/data/database.g.dart` es generado (build_runner): no lo leas.

## Arranque y tema
- `lib/main.dart`: abre la base y decide la pantalla: Entrada › ElegirPlan (solo si `cobrosActivos`) › CompletarPerfil › Shell.
- `lib/theme.dart`: paletas de color (KipuEstilo, KipuColores).
- `lib/screens/shell.dart`: menú lateral (íconos en cuadritos de color, se pliega a solo íconos y lo recuerda en `menu_plegado`) y secciones (Shell, MenuCajon).
- `lib/widgets/cuadrito.dart`: `colorSeccion`, `Cuadrito` (ícono en cuadrito de color) y `TituloSeccion` (título de pantalla con su cuadrito).
- `lib/widgets/para_hoy.dart`: `PanelParaHoy`, ventana de la campanita de Inicio (cumpleaños y agenda de hoy en grupos, próximo evento resaltado, «Abrir Mi calendario»); `iconoTipoEvento`.
- `lib/widgets/elegir_cumple.dart`: `elegirCumple` (día y mes, año opcional; `anioSinDar`), `textoCumple`.
- `lib/widgets/dictado.dart`: `Dictado`, botón para dictar por voz en un cuadro de texto (conclusiones y anecdotario). Signos dichos y unión del texto en `lib/data/dictado.dart`; motor en `lib/data/voz/` (Android: plugin speech_to_text; web: propio). Capturas: `tool/capturas/dictado_test.dart`.
- `lib/widgets/firma.dart`: `editarFirma` (dibujar o subir foto; PNG en ajuste `firma`), `VistaFirma`.

## Datos (lib/data)
- `database.dart`: tablas Drift, migraciones (`schemaVersion`, `_tabla`/`_columna`) y consultas.
- `cuenta.dart`: cuenta local, sesión y plan, `entrarConProveedor`; flag `cobrosActivos`; `versionLegal`. Datos profesionales (`guardarProfesional`: especialidad, nivel, dni, experiencia) y firma (`guardarFirma`, `leerFirmaDocente` para los PDF).
- `legal.dart`: textos de privacidad, términos y borrar cuenta. Genera las páginas web con `tool/legal_html.dart`.
- `respaldo.dart`: crear y restaurar copias (JSON gzip), copia anónima.
- `copias.dart`: copias automáticas (frecuencia, cuántas guardar, estado).
- `local/copias_local*.dart`: guardar copias en el equipo (io/web).
- `inicio_google.dart`: inicio de sesión con Google (Android: authenticate; web: botón oficial en `widgets/boton_google*.dart`).
- `inicio_facebook.dart`: inicio con Facebook (App ID; web carga el SDK, Android espera `facebookAndroidListo` con el hash de la llave). Token en `android/.../values/strings.xml`.
- `drive.dart`: `iniciarGoogle()` compartido; Google Drive (`driveClientIdWeb`, `driveAndroidListo`; subir, listar, bajar).
- `academico.dart`: año escolar, periodos (bimestre, trimestre…).
- `pasar_anio.dart`: pasar cursos y estudiantes al año siguiente (y deshacer). Cada curso tiene `anio`; `verCursos`, horario, buscador y cumpleaños muestran solo el año activo (`anioVisible`, `verAnios`).
- `paises.dart`: país, escalas de calificación.
- `cneb.dart`: competencias del CNEB (Minedu).
- `columnas.dart`, `columnas_db.dart`: opciones de las columnas del registro.
- `calculo.dart`: columnas calculadas (promedio, pesos, máx/mín).
- `colores_notas.dart`: color de la nota según tramos.
- `registro.dart`: colores del registro, resumen de la ficha, equipos.
- `reportes.dart`: datos de los reportes, % de aprobados, riesgo.
- `instrumentos.dart`, `instrumentos_ejemplos.dart`, `instrumentos_excel.dart`, `evaluacion_db.dart`: rúbricas, listas de cotejo y escalas; ejemplos; Excel; guardado.
- `planificacion.dart`, `planificacion_excel.dart`: unidades y sesiones; exportar a Excel.
- `diario_db.dart`: tipos de evento, repetir y recordar, ajustes de avisos.
- `avisos.dart`, `recordatorios.dart`: calcula y programa notificaciones (exactas o inexactas).
- `preferencias.dart`: tamaño de letra y PIN.
- `demo.dart`, `demo_elite.dart`, `demo_planificacion.dart`: datos de ejemplo (cuenta de prueba).

## Pantallas (lib/screens)
- `entrada.dart`: crear cuenta, iniciar sesión, cuenta de prueba, ElegirPlan. Capturas: `tool/capturas/login_test.dart`.
- `bienvenida.dart`: completar perfil (paso 2 de 2; PC en tarjeta sobre el fondo de color, con vista previa a la izquierda) y editar perfil. Capturas: `tool/capturas/perfil_test.dart`.
- `clave.dart`: recuperar y cambiar la contraseña, pregunta de recuperación y `ProtegerCuenta` (una vez, al entrar sin pregunta). Lógica en `data/cuenta.dart`. Capturas: `tool/capturas/ventanas_pequenas_test.dart`.
- `inicio.dart`: Inicio (`_InicioState` carga una vez los datos de Reportes para Niveles de logro y Necesitan apoyo; encabezado con buscador de estudiantes que abre su ficha, `BotonCampana` y `FotoPerfil` con insignia de verificado si hay plan pagado; «Empieza en 3 pasos», clases de hoy, contadores, estadísticas, banner con frase del día de `data/frases.dart`, `MiCalendario` con semana, selector de mes y agenda del día). Capturas: `tool/capturas/inicio_test.dart` y `calendario_test.dart`.
- `cuenta.dart`: menú de cuenta (íconos de color), Mi perfil (cabecera, números, mis datos, datos profesionales, firma, cuenta), borrar cuenta, planes, PantallaLegal. Capturas: `tool/capturas/mi_perfil_test.dart`.
- `configuracion.dart`: Configuración › General.
- `mas_ajustes.dart`: tamaño de letra y PIN. `pin.dart`: pantalla de bloqueo, elegir y pedir el PIN (`TecladoPin`). Capturas: `tool/capturas/importar_ajustes_test.dart` (también importar estudiantes).
- `config_academica.dart`: año (semanas y días de clase), periodos («Repartir el año» si faltan fechas), escalas (vista previa al crear), promedio y redondeo. Capturas: `tool/capturas/academica_test.dart`.
- `competencias.dart`: competencias y criterios por nivel (empieza en el nivel de Mi perfil), con los instrumentos listos de cada una (ver y agregar a Mi biblioteca).
- `cursos.dart`: colegios y cursos (crear y editar).
- `pasar_anio.dart`: ventana «Pasar al año», botón del año y aviso en Mis cursos. Capturas: `tool/capturas/pasar_anio_test.dart`.
- `estudiantes.dart`: avatar e importar estudiantes (pegar lista con `leerLista`, Excel; se revisa antes de guardar; `agregarEstudiantes` no repite).
- `ficha_estudiante.dart`: ficha del estudiante (datos, notas, asistencia). El acceso a la app de estudio está oculto con `appEstudioActiva`. Capturas: `tool/capturas/ficha_test.dart`.
- `registro.dart` (6.7k líneas): registro auxiliar: hojas, columnas, notas, conducta. Barra en `_Cabecera`; opciones en `_opciones` (botón + abajo). Usa grep siempre. Capturas: `tool/capturas/registro_test.dart`, `registro_ventanas_test.dart` (poner nota, columna, equipos, colores) y `registro_calculo_test.dart` (columna calculada, descarga).
- `registro_exportar.dart`: registro a PDF/Excel.
- `registro_cneb.dart` (part de `registro.dart`): modelo CNEB: tabla por competencias, nivel de logro, conclusión descriptiva y ventana «Modelo de registro». Datos en `lib/data/registro_cneb.dart` (sin tablas nuevas: ajustes + tabla Notas). Capturas: `tool/capturas/registro_cneb_test.dart`.
- `lib/data/modelos_conclusion.dart`: modelos de conclusión descriptiva: 4 de Kipu por nivel y competencia, los del docente (ajuste `modelos_conclusion`) y su plantilla de Excel.
- `refuerzo.dart` (part de `registro.dart`): ventana «Plan de refuerzo»: grupos por competencia (CNEB) o evaluación (libre) con meta y actividades editables. Datos y actividades sugeridas en `lib/data/refuerzo.dart` (ajuste `refuerzo_curso_<id>`); PDF en `refuerzo_exportar.dart`. Capturas: `tool/capturas/refuerzo_test.dart`.
- `registro_cneb_exportar.dart`: registro CNEB a PDF/Excel (con hoja Resumen para el SIAGIE).
- `calculo_form.dart`: editor de columnas calculadas.
- `evaluacion.dart`, `instrumento_editor.dart`, `instrumento_pdf.dart`: evaluación con instrumentos; editor (rúbrica en tabla en PC y en tarjetas en el celular) y pantalla para evaluar; PDF. Capturas: `tool/capturas/instrumentos_test.dart`.
- `asistencia.dart`, `asistencia_exportar.dart`: pasar lista; reporte de asistencia.
- `horario.dart`, `horario_datos.dart`, `horario_exportar.dart`: horario semanal; filas; PDF.
- `planificacion.dart`, `planificacion_unidad.dart`, `planificacion_exportar.dart`: vistas Año y Semana; ficha de la unidad; descargar. Capturas de descargas: `tool/capturas/descargas_test.dart`.
- `diario.dart`, `diario_estudiantes.dart`: Mi diario (agenda, pendientes, anecdotario); evidencias por estudiante.
- `reunion.dart` (part de `diario_estudiantes.dart`): reuniones con la familia: lista (`Reuniones`), las de un estudiante en su ficha (`ReunionesDe`) y ventana con Citación y Acta (`editarReunion`). Datos en `lib/data/reuniones.dart` (fila de Anecdotas + ajuste `reunion_datos_<id>`); PDF en `reunion_exportar.dart`. Capturas: `tool/capturas/reuniones_test.dart`.
- `aviso_familias.dart` (part de `diario_estudiantes.dart`): `avisarFamilias`: el mismo aviso para un curso, familia por familia por WhatsApp (desde Mi diario › Reuniones y el botón + del registro). Plantillas y datos en `lib/data/aviso_familias.dart` (ajuste `aviso_familias_<cursoId>`). Capturas: `tool/capturas/aviso_familias_test.dart`.
- `aviso_rapido.dart` (part de `diario_estudiantes.dart`): `avisarAsistencia` (botón «Avisar» al terminar la lista) y `avisarTrabajo` (menú de la columna del registro): WhatsApp a quienes faltaron, llegaron tarde o no presentaron. Mensajes del docente en el ajuste `mensajes_rapidos`; a quién ya se avisó, en `avisados_curso_<id>`. Capturas: `tool/capturas/aviso_rapido_test.dart`.
- `dias_trabajo.dart` (part de `diario.dart`): pestaña «Días trabajados» de Mi diario: calendario del mes, total por colegio y corrección a mano. Datos en `lib/data/dias_trabajo.dart` (asistencia y diario de clases + ajuste `dias_trabajo_<colegioId>`); PDF en `dias_trabajo_exportar.dart`. Capturas: `tool/capturas/dias_trabajo_test.dart`.
- `reportes.dart`, `reportes_exportar.dart`: reportes con gráficos; PDF/Excel.
- `apoyo_exportar.dart`: PDF «Necesitan apoyo» por colegio, grado y sección (`pdfApoyo`, `criteriosApoyo`); la tarjeta está en Inicio y usa `enRiesgo` de Reportes.
- `copias.dart`: Sincronizar: copias de seguridad y Google Drive (en la web sin Drive solo ofrece descargar). Capturas: `tool/capturas/copias_test.dart`.
- `ayuda.dart`: `mostrarAyuda`: temas que abren su sección y correo de soporte.

## Widgets (lib/widgets)
- `kipu_icono.dart`: íconos propios. `graficos.dart`: dona y barras. `calendario_rango.dart`: elegir rango de fechas. `selector_color.dart`: colores y segmentos. `ventana.dart`: diálogo con cabecera (`CabeceraVentana`); `DialogoKipu`, `preguntar` y `elegirOpcion` para ventanas cortas (no usar AlertDialog), `AvisoError`. `fondo_kipu.dart`: fondo de color, logo blanco, tarjeta (PC) y hoja (celular) de entrada, bienvenida y bloqueo. `descarga.dart`: `descargarArchivo`, toda descarga PDF/Excel pasa por aquí (avisos y errores).

## Marca
- `assets/logo/`: logo SVG (horizontal, horizontal blanco, vertical, ícono). Lo usa `entrada.dart` con flutter_svg.
- Íconos: `android/app/src/main/res/mipmap-*` (ic_launcher y ic_launcher_foreground, adaptable en `mipmap-anydpi-v26`), `web/icons/`, `web/favicon.png`.

## Web y Android
- `web/index.html`: entrada web. `web/privacidad.html`, `terminos.html`, `borrar-cuenta.html`: generados por `dart run tool/legal_html.dart`.
- `android/app/build.gradle.kts`: paquete, targetSdk ≥ 36 y llave (secretos KIPU_KEYSTORE_*).
- `android/app/src/main/AndroidManifest.xml`: permisos (internet, notificaciones, alarmas exactas, micrófono para dictar).

## Pruebas y herramientas
- `test/*.dart`: pruebas por tema (calculo, respaldo, migracion, demo, reportes…). Se corren con `flutter test`.
- `tool/capturas/*_test.dart`: capturas de pantalla (workflow Capturas). `login_test.dart`: login en PC y celular.
- `tool/legal_html.dart`: genera las páginas legales.

## GitHub Actions
- `verificar.yml`, `verificar-android.yml`: análisis, pruebas y build de prueba en cada PR.
- `publicar.yml`: al unir a main publica la web (Pages) y el APK «ultima». Cancélalo si no se pidió publicar.
- `play-store.yml`: arma el .aab para Play, solo a mano.
- `capturas.yml`: genera capturas en la rama «capturas».
