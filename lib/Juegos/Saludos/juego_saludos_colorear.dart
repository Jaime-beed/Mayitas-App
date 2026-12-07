import 'dart:async';
import 'dart:math';
import 'dart:ui' as ui;

import 'package:firebase_database/firebase_database.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:gal/gal.dart';

import '../../Services/audio_service.dart';
import '../../Services/progreso_service.dart';
import '../instrucciones_juego.dart';

// =====================================================
// JUEGO: SALUDOS EN MAYA (Diálogo + Colorear)
// Proyecto: Mayitas
//
// Cada uno de los 4 niveles progresivos tiene 2 fases:
//   Fase 1 (Conversación): La primera burbuja ya tiene su frase
//     en maya + botón de audio. El niño escucha y arrastra la
//     respuesta correcta desde la caja de respuestas a la
//     segunda burbuja vacía.
//   Fase 2 (¡Pintemos el dibujo!): Al acertar, recibe un mensaje
//     de felicitación y se desbloquean los 17 colores oficiales
//     del vocabulario maya, cubeta de pintura, zoom con 2 dedos
//     y botones + / -, contador de puntos y guardado en galería.
//
// Colores, frases y audios se cargan desde Firebase
// (`Vocabulario/Colores` y `Vocabulario/Saludos`) con respaldo local.
// =====================================================

enum _FaseJuego { dialogo, colorear }

/// Color predeterminado de la paleta con su nombre en maya y español.
class ColorPaleta {
  final String id;
  final String maya;
  final String espanol;
  final Color color;
  final Color colorBorde;
  final String? rutaAudio;

  const ColorPaleta({
    required this.id,
    required this.maya,
    required this.espanol,
    required this.color,
    required this.colorBorde,
    this.rutaAudio,
  });

  ColorPaleta copiarCon({
    String? maya,
    String? espanol,
    String? rutaAudio,
  }) {
    return ColorPaleta(
      id: id,
      maya: maya ?? this.maya,
      espanol: espanol ?? this.espanol,
      color: color,
      colorBorde: colorBorde,
      rutaAudio: rutaAudio ?? this.rutaAudio,
    );
  }
}

/// Opción arrastrable para completar la segunda burbuja de diálogo.
class OpcionRespuesta {
  final String id;
  final String maya;
  final String espanol;
  final bool esCorrecta;
  final String? rutaAudio;

  const OpcionRespuesta({
    required this.id,
    required this.maya,
    required this.espanol,
    required this.esCorrecta,
    this.rutaAudio,
  });

  OpcionRespuesta copiarCon({
    String? maya,
    String? espanol,
    String? rutaAudio,
  }) {
    return OpcionRespuesta(
      id: id,
      maya: maya ?? this.maya,
      espanol: espanol ?? this.espanol,
      esCorrecta: esCorrecta,
      rutaAudio: rutaAudio ?? this.rutaAudio,
    );
  }
}

/// Burbuja de diálogo flotante posicionada en proporciones (0..1)
/// respecto al rectángulo real de la ilustración.
class BurbujaDialogo {
  final String maya;
  final String espanol;
  final double fx;
  final double fy;
  final double fw;
  final double fh;
  final double tx;
  final double ty;
  final Color colorBorde;
  final String? rutaAudio;

  const BurbujaDialogo({
    required this.maya,
    required this.espanol,
    required this.fx,
    required this.fy,
    required this.fw,
    required this.fh,
    required this.tx,
    required this.ty,
    required this.colorBorde,
    this.rutaAudio,
  });

  BurbujaDialogo copiarCon({
    String? maya,
    String? espanol,
    String? rutaAudio,
  }) {
    return BurbujaDialogo(
      maya: maya ?? this.maya,
      espanol: espanol ?? this.espanol,
      fx: fx,
      fy: fy,
      fw: fw,
      fh: fh,
      tx: tx,
      ty: ty,
      colorBorde: colorBorde,
      rutaAudio: rutaAudio ?? this.rutaAudio,
    );
  }
}

/// Escena del módulo de saludos con su ilustración, burbujas y opciones.
class EscenaSaludo {
  final String id;
  final String titulo;
  final String dificultad;
  final String rutaImagen;
  final BurbujaDialogo burbujaInicial;
  final BurbujaDialogo burbujaRespuesta;
  final List<OpcionRespuesta> opciones;

  const EscenaSaludo({
    required this.id,
    required this.titulo,
    required this.dificultad,
    required this.rutaImagen,
    required this.burbujaInicial,
    required this.burbujaRespuesta,
    required this.opciones,
  });

  EscenaSaludo copiarCon({
    String? rutaImagen,
    BurbujaDialogo? burbujaInicial,
    BurbujaDialogo? burbujaRespuesta,
    List<OpcionRespuesta>? opciones,
  }) {
    return EscenaSaludo(
      id: id,
      titulo: titulo,
      dificultad: dificultad,
      rutaImagen: rutaImagen ?? this.rutaImagen,
      burbujaInicial: burbujaInicial ?? this.burbujaInicial,
      burbujaRespuesta: burbujaRespuesta ?? this.burbujaRespuesta,
      opciones: opciones ?? this.opciones,
    );
  }
}

class JuegoSaludosColorear extends StatefulWidget {
  const JuegoSaludosColorear({super.key});

  @override
  State<JuegoSaludosColorear> createState() => _JuegoSaludosColorearState();
}

class _JuegoSaludosColorearState extends State<JuegoSaludosColorear> {
  static const String imagenFondo = 'assets/Fondos/FondoJuego.png';
  static const String imagenBorde = 'assets/Fondos/borde.png';

  // Música propia del juego de Saludos (cuando tengas la canción, guárdala en
  // assets/music/saludos.mp3 y declárala en pubspec.yaml).
  static const String musicaJuego = 'music/saludos.mp3';

  // =====================================================
  // LINKS DE LAS IMÁGENES PARA COLOREAR (PONER AQUÍ MANUALMENTE)
  // Reemplaza cada ruta por el link https:// de Firebase Storage cuando
  // quieras cargarlas desde la nube. El coloreado soporta URLs y assets.
  // =====================================================
  static const String _urlImagenNivel1BuenosDias =
      'https://firebasestorage.googleapis.com/v0/b/mayitas-9bde2.firebasestorage.app/o/Saludos%2Fsaludo_1_buenos_dias.webp?alt=media&token=b51cff76-dccf-4a8f-ab56-bcacf1d20e39';
  static const String _urlImagenNivel2ComoEstas =
      'https://firebasestorage.googleapis.com/v0/b/mayitas-9bde2.firebasestorage.app/o/Saludos%2Fsaludo_2_como_estas.webp?alt=media&token=bfdf3d01-191d-42bf-96cf-ff5d28ef7aaf';
  static const String _urlImagenNivel3MiPapa =
      'https://firebasestorage.googleapis.com/v0/b/mayitas-9bde2.firebasestorage.app/o/Saludos%2Fsaludo_3_papa.webp?alt=media&token=bfdf3d01-191d-42bf-96cf-ff5d28ef7aaf';
  static const String _urlImagenNivel4AmigaNueva =
      'https://firebasestorage.googleapis.com/v0/b/mayitas-9bde2.firebasestorage.app/o/Saludos%2Fsaludo_4_ella.webp?alt=media&token=bfdf3d01-191d-42bf-96cf-ff5d28ef7aaf';

  // Resolución de trabajo para la cubeta (nítida en tablet y rápida en CPU).
  static const int _anchoTrabajo = 960;

  // Umbral de brillo para detectar contornos negros y protegerlos de la pintura.
  static const int _umbralLinea = 175;

  static const Color _moradoBurbuja = Color(0xFF9B6BE0);
  static const Color _turquesaBurbuja = Color(0xFF00A091);

  // 17 colores de respaldo (se actualizan en vivo con Vocabulario/Colores de Firebase).
  static const List<ColorPaleta> _paletaColoresRespaldo = [
    ColorPaleta(
      id: 'verde',
      maya: "Ya'ax",
      espanol: 'Verde',
      color: Color(0xFF3C9A2E),
      colorBorde: Color(0xFF25641B),
    ),
    ColorPaleta(
      id: 'verde_claro',
      maya: "Sam ya'ax",
      espanol: 'Verde claro',
      color: Color(0xFF8BC34A),
      colorBorde: Color(0xFF558B2F),
    ),
    ColorPaleta(
      id: 'rojo',
      maya: 'Chak',
      espanol: 'Rojo',
      color: Color(0xFFD32F2F),
      colorBorde: Color(0xFF8E1B1B),
    ),
    ColorPaleta(
      id: 'rosa',
      maya: 'Sam chak',
      espanol: 'Rosa',
      color: Color(0xFFF06292),
      colorBorde: Color(0xFFAD1457),
    ),
    ColorPaleta(
      id: 'amarillo',
      maya: "K'an",
      espanol: 'Amarillo',
      color: Color(0xFFF2B600),
      colorBorde: Color(0xFFB38300),
    ),
    ColorPaleta(
      id: 'amarillo_claro',
      maya: "Sam k'aan",
      espanol: 'Amarillo claro',
      color: Color(0xFFFFDFB0),
      colorBorde: Color(0xFFC49A6C),
    ),
    ColorPaleta(
      id: 'amarillo_medio',
      maya: "K'anil k'aan",
      espanol: 'Amarillo medio',
      color: Color(0xFFFFC107),
      colorBorde: Color(0xFFC79100),
    ),
    ColorPaleta(
      id: 'naranja',
      maya: "Chak k'an",
      espanol: 'Naranja',
      color: Color(0xFFF57C00),
      colorBorde: Color(0xFFA85100),
    ),
    ColorPaleta(
      id: 'azul',
      maya: "Ch'ooh",
      espanol: 'Azul',
      color: Color(0xFF1E6FD9),
      colorBorde: Color(0xFF12468C),
    ),
    ColorPaleta(
      id: 'azul_cielo',
      maya: "Sam ch'ooh",
      espanol: 'Azul cielo',
      color: Color(0xFF64B5F6),
      colorBorde: Color(0xFF1976D2),
    ),
    ColorPaleta(
      id: 'azul_marino',
      maya: "Boox ch'ooh",
      espanol: 'Azul marino',
      color: Color(0xFF1B3B6F),
      colorBorde: Color(0xFF0D2142),
    ),
    ColorPaleta(
      id: 'azul_turquesa',
      maya: "Tuunich ch'ooh",
      espanol: 'Azul turquesa',
      color: Color(0xFF00ACC1),
      colorBorde: Color(0xFF007C91),
    ),
    ColorPaleta(
      id: 'castano',
      maya: 'Chukwa',
      espanol: 'Castaño',
      color: Color(0xFFA1683A),
      colorBorde: Color(0xFF6E4321),
    ),
    ColorPaleta(
      id: 'cafe',
      maya: 'Chukwa',
      espanol: 'Café',
      color: Color(0xFF6D4C41),
      colorBorde: Color(0xFF3E2723),
    ),
    ColorPaleta(
      id: 'gris',
      maya: 'Sak boox',
      espanol: 'Gris',
      color: Color(0xFF9E9E9E),
      colorBorde: Color(0xFF616161),
    ),
    ColorPaleta(
      id: 'negro',
      maya: 'Boox',
      espanol: 'Negro',
      color: Color(0xFF2B2B2B),
      colorBorde: Color(0xFF111111),
    ),
    ColorPaleta(
      id: 'blanco',
      maya: 'Sak',
      espanol: 'Blanco',
      color: Color(0xFFFFFFFF),
      colorBorde: Color(0xFF9E9E9E),
    ),
  ];

  static const List<EscenaSaludo> _escenasRespaldo = [
    EscenaSaludo(
      id: 'buenos_dias',
      titulo: '¡Buenos días, amigos!',
      dificultad: 'Fácil',
      rutaImagen: _urlImagenNivel1BuenosDias,
      burbujaInicial: BurbujaDialogo(
        maya: "Ma'alob k'iin, Ana",
        espanol: 'Buenos días, Ana',
        fx: 0.02,
        fy: 0.03,
        fw: 0.31,
        fh: 0.175,
        tx: 0.19,
        ty: 0.24,
        colorBorde: _moradoBurbuja,
      ),
      burbujaRespuesta: BurbujaDialogo(
        maya: "Ma'alob k'iin, Daniel",
        espanol: 'Buenos días, Daniel',
        fx: 0.67,
        fy: 0.03,
        fw: 0.31,
        fh: 0.175,
        tx: 0.80,
        ty: 0.24,
        colorBorde: _turquesaBurbuja,
      ),
      opciones: [
        OpcionRespuesta(
          id: 'n1_ok',
          maya: "Ma'alob k'iin, Daniel",
          espanol: 'Buenos días, Daniel',
          esCorrecta: true,
        ),
        OpcionRespuesta(
          id: 'n1_d1',
          maya: "Ka'aka'te'",
          espanol: 'Al rato',
          esCorrecta: false,
        ),
        OpcionRespuesta(
          id: 'n1_d2',
          maya: 'Xeen',
          espanol: '¡Vete!',
          esCorrecta: false,
        ),
      ],
    ),
    EscenaSaludo(
      id: 'como_estas',
      titulo: 'Saludando a un amigo',
      dificultad: 'Medio',
      rutaImagen: _urlImagenNivel2ComoEstas,
      burbujaInicial: BurbujaDialogo(
        maya: 'Bix a beel?',
        espanol: '¿Cómo estás?',
        fx: 0.05,
        fy: 0.05,
        fw: 0.36,
        fh: 0.18,
        tx: 0.24,
        ty: 0.29,
        colorBorde: _moradoBurbuja,
      ),
      burbujaRespuesta: BurbujaDialogo(
        maya: "Ma'alob!",
        espanol: 'Bien',
        fx: 0.44,
        fy: 0.05,
        fw: 0.34,
        fh: 0.18,
        tx: 0.66,
        ty: 0.29,
        colorBorde: _turquesaBurbuja,
      ),
      opciones: [
        OpcionRespuesta(
          id: 'n2_ok',
          maya: "Ma'alob!",
          espanol: 'Bien',
          esCorrecta: true,
        ),
        OpcionRespuesta(
          id: 'n2_d1',
          maya: "Tu'ux?",
          espanol: '¿Dónde?',
          esCorrecta: false,
        ),
        OpcionRespuesta(
          id: 'n2_d2',
          maya: "Ba'axten?",
          espanol: '¿Por qué?',
          esCorrecta: false,
        ),
      ],
    ),
    EscenaSaludo(
      id: 'mi_papa',
      titulo: '¡Te presento a mi papá!',
      dificultad: 'Difícil',
      rutaImagen: _urlImagenNivel3MiPapa,
      burbujaInicial: BurbujaDialogo(
        maya: "A wojel wáaj bix u k'aaba' in yuum?",
        espanol: '¿Sabes cómo se llama mi papá?',
        fx: 0.385,
        fy: 0.04,
        fw: 0.335,
        fh: 0.205,
        tx: 0.57,
        ty: 0.32,
        colorBorde: _moradoBurbuja,
      ),
      burbujaRespuesta: BurbujaDialogo(
        maya: "Ma' in wojel bix u k'aaba'i'.",
        espanol: 'No sé cómo se llama.',
        fx: 0.73,
        fy: 0.06,
        fw: 0.255,
        fh: 0.19,
        tx: 0.84,
        ty: 0.32,
        colorBorde: _turquesaBurbuja,
      ),
      opciones: [
        OpcionRespuesta(
          id: 'n3_ok',
          maya: "Ma' in wojel bix u k'aaba'i'.",
          espanol: 'No sé cómo se llama.',
          esCorrecta: true,
        ),
        OpcionRespuesta(
          id: 'n3_d1',
          maya: "Ka'aka'te'",
          espanol: 'Al rato',
          esCorrecta: false,
        ),
        OpcionRespuesta(
          id: 'n3_d2',
          maya: "Ts'e'ets'ek",
          espanol: 'Un poco',
          esCorrecta: false,
        ),
      ],
    ),
    EscenaSaludo(
      id: 'amiga_nueva',
      titulo: '¿Quién es la amiga nueva?',
      dificultad: 'Muy difícil',
      rutaImagen: _urlImagenNivel4AmigaNueva,
      burbujaInicial: BurbujaDialogo(
        maya: "A wojel wáaj bix u k'aaba' leti'?",
        espanol: '¿Sabes cómo se llama ella?',
        fx: 0.025,
        fy: 0.04,
        fw: 0.35,
        fh: 0.195,
        tx: 0.21,
        ty: 0.29,
        colorBorde: _moradoBurbuja,
      ),
      burbujaRespuesta: BurbujaDialogo(
        maya: "Ma' in wojel bix u k'aaba'i'.",
        espanol: 'No sé cómo se llama ella.',
        fx: 0.39,
        fy: 0.04,
        fw: 0.32,
        fh: 0.195,
        tx: 0.46,
        ty: 0.29,
        colorBorde: _turquesaBurbuja,
      ),
      opciones: [
        OpcionRespuesta(
          id: 'n4_ok',
          maya: "Ma' in wojel bix u k'aaba'i'.",
          espanol: 'No sé cómo se llama ella.',
          esCorrecta: true,
        ),
        OpcionRespuesta(
          id: 'n4_d1',
          maya: "Ma' in wojel tu'ux ka taali'.",
          espanol: 'No sé de dónde vienes.',
          esCorrecta: false,
        ),
        OpcionRespuesta(
          id: 'n4_d2',
          maya: "Bix a k'aaba'?",
          espanol: '¿Cómo te llamas?',
          esCorrecta: false,
        ),
      ],
    ),
  ];

  final Random _random = Random();
  List<ColorPaleta> _paletaColores =
      List<ColorPaleta>.from(_paletaColoresRespaldo);
  List<EscenaSaludo> _escenas = List<EscenaSaludo>.from(_escenasRespaldo);
  final Map<String, Uint8List> _cacheBytesImagenes = {};
  int _indiceEscena = 0;

  // Progreso guardado por nivel para no perder el diálogo ni el dibujo al cambiar de escena.
  final Map<String, _ProgresoEscena> _progresoPorEscena = {};

  // Contador de puntos (igual que los demás juegos de Mayitas).
  int _puntos = 0;
  final Set<String> _nivelesDialogoSumados = {};
  final Set<String> _nivelesColoreoSumados = {};

  // Fase actual del nivel: primero diálogo, luego colorear.
  _FaseJuego _fase = _FaseJuego.dialogo;
  bool _respuestaAcertada = false;
  bool _errorReciente = false;
  List<OpcionRespuesta> _opcionesBarajadas = [];
  Timer? _timerError;

  // Sugerencia breve de zoom (~3 segundos al entrar a colorear).
  bool _mostrarTipZoom = false;
  Timer? _timerTipZoom;

  // Guardado de dibujo en la galería.
  bool _guardandoImagen = false;

  late ColorPaleta _colorActivo = _paletaColores.first;
  bool _modoBorrador = false;
  final ScrollController _scrollPaleta = ScrollController();

  // Estado del lienzo de píxeles para la escena actual.
  bool _cargandoImagen = true;
  bool _rellenando = false;
  int _imgW = 0;
  int _imgH = 0;
  ui.Image? _imagenLineas;
  ui.Image? _imagenRelleno;
  Uint8List? _esLinea;
  Uint8List? _pixelesRelleno;
  int _toquesPintados = 0;
  int _versionLienzo = 0;
  int _cargaId = 0;

  // Controlador para acercar/alejar con dos dedos o botones + / -.
  final TransformationController _zoomController = TransformationController();
  double _escalaActual = 1.0;
  Size _ultimoTamanoLienzo = Size.zero;

  EscenaSaludo get _escenaActual => _escenas[_indiceEscena];
  bool get _estaConZoom => _escalaActual > 1.03;

  @override
  void initState() {
    super.initState();
    SystemChrome.setPreferredOrientations([
      DeviceOrientation.landscapeLeft,
      DeviceOrientation.landscapeRight,
    ]);
    AudioService.instance.reproducirMusica(musicaJuego);
    _zoomController.addListener(_actualizarEstadoZoom);
    _prepararEscenaActual();
    _cargarDatosDesdeFirebase();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      mostrarInstruccionesJuego(
        context,
        titulo: 'Saludos y colorear',
        icono: Icons.forum_rounded,
        color: const Color(0xFF9B6BE0),
        pasos: const [
          'Escucha el saludo en maya y arrastra la respuesta correcta a la burbuja vacía.',
          'Al completar la conversación desbloquearás los colores en maya.',
          'Toca un color para escucharlo y toca el dibujo para pintarlo.',
        ],
      );
    });
  }

  @override
  void dispose() {
    unawaited(_registrarXpColoreoActualSiAplica());
    _timerError?.cancel();
    _timerTipZoom?.cancel();
    _scrollPaleta.dispose();
    _zoomController.removeListener(_actualizarEstadoZoom);
    _zoomController.dispose();
    AudioService.instance.detenerPronunciacion();
    AudioService.instance.reproducirMusica('music/menu.mp3');

    final imagenesADisponer = <ui.Image>{
      ?_imagenLineas,
      ?_imagenRelleno,
      for (final p in _progresoPorEscena.values) ...[
        ?p.imagenLineas,
        ?p.imagenRelleno,
      ],
    };
    for (final img in imagenesADisponer) {
      img.dispose();
    }

    SystemChrome.setPreferredOrientations([
      DeviceOrientation.landscapeLeft,
      DeviceOrientation.landscapeRight,
    ]);
    super.dispose();
  }

  // ---------- Carga de colores, frases y audios desde Firebase ----------

  static String _normalizarClave(String texto) {
    return texto
        .toLowerCase()
        .replaceAll('á', 'a')
        .replaceAll('é', 'e')
        .replaceAll('í', 'i')
        .replaceAll('ó', 'o')
        .replaceAll('ú', 'u')
        .replaceAll('ü', 'u')
        .replaceAll('ñ', 'n')
        .replaceAll(RegExp(r'[¡!¿?.,]'), '')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
  }

  Future<void> _cargarDatosDesdeFirebase() async {
    await Future.wait([
      _cargarColoresDesdeFirebase(),
      _cargarSaludosDesdeFirebase(),
    ]);
  }

  /// Sincroniza la paleta de 17 colores (nombre maya, traducción y audio)
  /// con `Vocabulario/Colores` en Firebase Realtime Database.
  Future<void> _cargarColoresDesdeFirebase() async {
    try {
      final snapshot =
          await FirebaseDatabase.instance.ref('Vocabulario/Colores').get();
      if (!snapshot.exists || snapshot.value is! Map) return;

      final mapa = snapshot.value as Map<dynamic, dynamic>;
      final porTraduccion = <String, ({String maya, String espanol, String audio})>{};
      final porMaya = <String, ({String maya, String espanol, String audio})>{};

      mapa.forEach((clave, raw) {
        if (raw is! Map) return;
        final maya = (raw['Maya'] ?? raw['maya'] ?? clave).toString().trim();
        final traduccion =
            (raw['Traducción'] ?? raw['Traduccion'] ?? '').toString().trim();
        final audio = (raw['Audio'] ?? raw['audio'] ?? '').toString().trim();
        if (maya.isEmpty) return;

        final entrada = (maya: maya, espanol: traduccion, audio: audio);
        porMaya[_normalizarClave(maya)] = entrada;

        // Soporta traducciones combinadas como "Castaño , Café" -> castano y cafe.
        for (final parte in traduccion.split(',')) {
          final norm = _normalizarClave(parte);
          if (norm.isNotEmpty) {
            porTraduccion[norm] = (
              maya: maya,
              espanol: parte.trim(),
              audio: audio,
            );
          }
        }
      });

      final actualizada = _paletaColores.map((c) {
        final match = porTraduccion[_normalizarClave(c.espanol)] ??
            porMaya[_normalizarClave(c.maya)];
        if (match == null) return c;
        return c.copiarCon(
          maya: match.maya.isNotEmpty ? match.maya : null,
          espanol: match.espanol.isNotEmpty ? match.espanol : null,
          rutaAudio: match.audio.isNotEmpty ? match.audio : c.rutaAudio,
        );
      }).toList();

      if (!mounted) return;
      setState(() {
        _paletaColores = actualizada;
        _colorActivo = _paletaColores.firstWhere(
          (c) => c.id == _colorActivo.id,
          orElse: () => _paletaColores.first,
        );
      });
    } catch (e) {
      debugPrint('JuegoSaludos: error al cargar Vocabulario/Colores: $e');
    }
  }

  /// Sincroniza frases, traducciones y audios de las burbujas y opciones
  /// con `Vocabulario/Saludos` en Firebase Realtime Database.
  Future<void> _cargarSaludosDesdeFirebase() async {
    try {
      final snapshot =
          await FirebaseDatabase.instance.ref('Vocabulario/Saludos').get();
      if (!snapshot.exists || snapshot.value is! Map) return;

      final mapa = snapshot.value as Map<dynamic, dynamic>;
      final entradas = <({
        String normMaya,
        String normEsp,
        String maya,
        String espanol,
        String audio,
      })>[];

      mapa.forEach((clave, raw) {
        if (raw is! Map) return;
        final maya = (raw['Maya'] ?? raw['maya'] ?? clave).toString().trim();
        final traduccion =
            (raw['Traducción'] ?? raw['Traduccion'] ?? '').toString().trim();
        final audio = (raw['Audio'] ?? raw['audio'] ?? '').toString().trim();
        if (maya.isEmpty) return;

        entradas.add((
          normMaya: _normalizarClave(maya),
          normEsp: _normalizarClave(traduccion),
          maya: maya,
          espanol: traduccion,
          audio: audio,
        ));
      });

      ({
        String maya,
        String espanol,
        String audio,
        bool esPrefijo,
      })? buscarFrase(String mayaActual, String espActual) {
        final nm = _normalizarClave(mayaActual);
        final ne = _normalizarClave(espActual);

        // 1. Coincidencia exacta por Maya o Español (ignorando acentos y signos).
        for (final e in entradas) {
          if (e.normMaya == nm || (ne.isNotEmpty && e.normEsp == ne)) {
            return (
              maya: e.maya,
              espanol: e.espanol,
              audio: e.audio,
              esPrefijo: false,
            );
          }
        }

        // 2. Coincidencia por frase base (ej. "Ma'alob k'iin" para "Ma'alob k'iin, Ana").
        for (final e in entradas) {
          if (e.normMaya.isNotEmpty && nm.startsWith(e.normMaya)) {
            return (
              maya: e.maya,
              espanol: e.espanol,
              audio: e.audio,
              esPrefijo: true,
            );
          }
        }
        return null;
      }

      BurbujaDialogo actualizarBurbuja(BurbujaDialogo b) {
        final match = buscarFrase(b.maya, b.espanol);
        if (match == null) return b;
        return b.copiarCon(
          maya: match.esPrefijo ? null : match.maya,
          espanol:
              match.esPrefijo || match.espanol.isEmpty ? null : match.espanol,
          rutaAudio: match.audio.isNotEmpty ? match.audio : b.rutaAudio,
        );
      }

      OpcionRespuesta actualizarOpcion(OpcionRespuesta o) {
        final match = buscarFrase(o.maya, o.espanol);
        if (match == null) return o;
        return o.copiarCon(
          maya: match.esPrefijo ? null : match.maya,
          espanol:
              match.esPrefijo || match.espanol.isEmpty ? null : match.espanol,
          rutaAudio: match.audio.isNotEmpty ? match.audio : o.rutaAudio,
        );
      }

      final escenasActualizadas = _escenas.map((escena) {
        return escena.copiarCon(
          burbujaInicial: actualizarBurbuja(escena.burbujaInicial),
          burbujaRespuesta: actualizarBurbuja(escena.burbujaRespuesta),
          opciones: escena.opciones.map(actualizarOpcion).toList(),
        );
      }).toList();

      if (!mounted) return;
      setState(() {
        _escenas = escenasActualizadas;
        final opcionesActualesPorId = {
          for (final o in _escenaActual.opciones) o.id: o,
        };
        _opcionesBarajadas = [
          for (final o in _opcionesBarajadas) opcionesActualesPorId[o.id] ?? o,
        ];
      });
    } catch (e) {
      debugPrint('JuegoSaludos: error al cargar Vocabulario/Saludos: $e');
    }
  }

  // ---------- Puntos y experiencia ----------

  Future<ResultadoXp?> _sumarPuntos(int cantidad) async {
    if (cantidad <= 0) return null;
    if (mounted) {
      setState(() => _puntos += cantidad);
    }
    try {
      return await ProgresoService.sumarExperiencia(cantidad);
    } catch (e) {
      debugPrint('JuegoSaludos: error al guardar experiencia: $e');
      return null;
    }
  }

  /// Si el alumno ya pintó la escena actual pero cambia de nivel, guarda o
  /// sale sin tocar "Listo", asegura que igualmente reciba la XP del coloreo.
  Future<ResultadoXp?> _registrarXpColoreoActualSiAplica() async {
    if (_fase == _FaseJuego.colorear &&
        _toquesPintados > 0 &&
        _nivelesColoreoSumados.add(_escenaActual.id)) {
      return _sumarPuntos(15);
    }
    return null;
  }

  // ---------- Preparación de escena y Fase 1 (Diálogo) ----------

  void _guardarProgresoEscenaActual() {
    if (_cargandoImagen || _imagenLineas == null || _imagenRelleno == null) {
      return;
    }
    _progresoPorEscena[_escenaActual.id] = _ProgresoEscena(
      fase: _fase,
      respuestaAcertada: _respuestaAcertada,
      opcionesBarajadas: List<OpcionRespuesta>.of(_opcionesBarajadas),
      imgW: _imgW,
      imgH: _imgH,
      imagenLineas: _imagenLineas,
      imagenRelleno: _imagenRelleno,
      esLinea: _esLinea,
      pixelesRelleno: _pixelesRelleno,
      toquesPintados: _toquesPintados,
    );
  }

  void _prepararEscenaActual() {
    _timerError?.cancel();
    _timerTipZoom?.cancel();
    _restablecerZoom();

    final guardado = _progresoPorEscena[_escenaActual.id];
    if (guardado != null &&
        guardado.imagenLineas != null &&
        guardado.imagenRelleno != null) {
      _cargaId++;
      setState(() {
        _fase = guardado.fase;
        _respuestaAcertada = guardado.respuestaAcertada;
        _errorReciente = false;
        _mostrarTipZoom = false;
        _opcionesBarajadas =
            List<OpcionRespuesta>.of(guardado.opcionesBarajadas);
        _modoBorrador = false;
        _cargandoImagen = false;
        _imgW = guardado.imgW;
        _imgH = guardado.imgH;
        _imagenLineas = guardado.imagenLineas;
        _imagenRelleno = guardado.imagenRelleno;
        _esLinea = guardado.esLinea;
        _pixelesRelleno = guardado.pixelesRelleno;
        _toquesPintados = guardado.toquesPintados;
        _versionLienzo++;
      });
      return;
    }

    final lista = List<OpcionRespuesta>.of(_escenaActual.opciones)
      ..shuffle(_random);
    setState(() {
      _fase = _FaseJuego.dialogo;
      _respuestaAcertada = false;
      _errorReciente = false;
      _mostrarTipZoom = false;
      _opcionesBarajadas = lista;
      _modoBorrador = false;
      _imagenLineas = null;
      _imagenRelleno = null;
      _esLinea = null;
      _pixelesRelleno = null;
    });
    _cargarImagenEscenaActual();
  }

  /// Reproduce el audio de una frase desde Firebase (o muestra aviso si aún no tiene audio).
  void _reproducirAudioTexto(String maya, String espanol, {String? rutaAudio}) {
    final audio = rutaAudio?.trim() ?? '';
    if (audio.isNotEmpty) {
      AudioService.instance.reproducirPronunciacion(audio);
      return;
    }

    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Row(
            children: [
              const Icon(Icons.volume_up_rounded, color: Color(0xFFFFE3A2)),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  '$maya ($espanol) · Audio próximamente',
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          duration: const Duration(seconds: 2),
        ),
      );
  }

  Future<void> _evaluarRespuestaSoltada(OpcionRespuesta opcion) async {
    if (_respuestaAcertada) return;

    if (opcion.esCorrecta) {
      setState(() {
        _respuestaAcertada = true;
        _errorReciente = false;
      });
      ResultadoXp? resultadoXp;
      bool sumoXp = false;
      if (_nivelesDialogoSumados.add(_escenaActual.id)) {
        sumoXp = true;
        resultadoXp = await _sumarPuntos(10);
      }
      if (!mounted) return;
      _mostrarFelicidadesParaPintar(
        xpGanado: sumoXp ? 10 : 0,
        resultadoXp: resultadoXp,
      );
    } else {
      _timerError?.cancel();
      setState(() => _errorReciente = true);
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(
            backgroundColor: Color(0xFFC62828),
            content: Text('¡Casi! Escucha las respuestas e inténtalo de nuevo.'),
            duration: Duration(seconds: 2),
          ),
        );
      _timerError = Timer(const Duration(milliseconds: 900), () {
        if (mounted) setState(() => _errorReciente = false);
      });
    }
  }

  void _activarFaseColorear() {
    _timerTipZoom?.cancel();
    setState(() {
      _fase = _FaseJuego.colorear;
      _mostrarTipZoom = true;
    });
    _timerTipZoom = Timer(const Duration(seconds: 3), () {
      if (mounted) setState(() => _mostrarTipZoom = false);
    });
  }

  void _mostrarFelicidadesParaPintar({
    int xpGanado = 0,
    ResultadoXp? resultadoXp,
  }) {
    final String textoXp = xpGanado > 0 ? ' (+$xpGanado XP)' : '';
    final String mensajeNivel =
        (resultadoXp != null && resultadoXp.subioDeNivel)
            ? '\n¡Subiste al nivel ${resultadoXp.nivelNuevo}!'
            : '';

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (contexto) => AlertDialog(
        backgroundColor: const Color(0xFFF7E0B0),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: const Column(
          children: [
            Icon(
              Icons.emoji_events_rounded,
              color: Color(0xFFD99A00),
              size: 54,
            ),
            SizedBox(height: 6),
            Text(
              '¡Felicidades!',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: Color(0xFF59371E),
                fontWeight: FontWeight.bold,
                fontSize: 28,
              ),
            ),
          ],
        ),
        content: SingleChildScrollView(
          child: Text(
            '¡Completaste muy bien la conversación!$textoXp$mensajeNivel\n\n'
            '${_escenaActual.burbujaInicial.maya}\n'
            '${_escenaActual.burbujaRespuesta.maya}\n\n'
            '¡Ahora vamos a pintarlo!',
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 17,
              color: Color(0xFF3D2918),
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        actionsAlignment: MainAxisAlignment.center,
        actions: [
          ElevatedButton.icon(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF9B6BE0),
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 12),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
            ),
            onPressed: () {
              Navigator.pop(contexto);
              _activarFaseColorear();
            },
            icon: const Icon(Icons.palette_rounded),
            label: const Text(
              '¡Vamos a pintarlo!',
              style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
    );
  }

  // ---------- Carga de imagen y cubeta (flood fill) ----------

  Future<Uint8List> _cargarBytesImagen(String ruta) async {
    final limpia = ruta.trim();
    final enCache = _cacheBytesImagenes[limpia];
    if (enCache != null) return enCache;

    Uint8List bytes;
    if (limpia.startsWith('http://') || limpia.startsWith('https://')) {
      final data = await NetworkAssetBundle(Uri.parse(limpia)).load(limpia);
      bytes = data.buffer.asUint8List();
    } else if (limpia.startsWith('gs://')) {
      final url =
          await FirebaseStorage.instance.refFromURL(limpia).getDownloadURL();
      final data = await NetworkAssetBundle(Uri.parse(url)).load(url);
      bytes = data.buffer.asUint8List();
    } else {
      final data = await rootBundle.load(limpia);
      bytes = data.buffer.asUint8List();
    }

    _cacheBytesImagenes[limpia] = bytes;
    return bytes;
  }

  Future<void> _cargarImagenEscenaActual() async {
    final miCarga = ++_cargaId;
    setState(() {
      _cargandoImagen = true;
      _toquesPintados = 0;
    });

    final Uint8List bytesImagen;
    try {
      bytesImagen = await _cargarBytesImagen(_escenaActual.rutaImagen);
    } catch (e) {
      debugPrint(
        'JuegoSaludos: error cargando imagen "${_escenaActual.rutaImagen}": $e',
      );
      if (!mounted || miCarga != _cargaId) return;
      setState(() => _cargandoImagen = false);
      return;
    }

    final codec = await ui.instantiateImageCodec(
      bytesImagen,
      targetWidth: _anchoTrabajo,
    );
    final frame = await codec.getNextFrame();
    final imagen = frame.image;
    final byteData = await imagen.toByteData(format: ui.ImageByteFormat.rawRgba);

    if (!mounted || miCarga != _cargaId) {
      imagen.dispose();
      return;
    }

    if (byteData == null) {
      imagen.dispose();
      setState(() => _cargandoImagen = false);
      return;
    }

    final w = imagen.width;
    final h = imagen.height;
    final totalPixeles = w * h;
    final orig = byteData.buffer.asUint8List();

    final esLinea = Uint8List(totalPixeles);
    final relleno = Uint8List(totalPixeles * 4)..fillRange(0, totalPixeles * 4, 255);

    for (int i = 0; i < totalPixeles; i++) {
      final o = i * 4;
      final lum = (orig[o] * 299 + orig[o + 1] * 587 + orig[o + 2] * 114) ~/ 1000;
      if (lum < _umbralLinea) {
        esLinea[i] = 1;
      }
    }

    final imagenRelleno = await _crearImagenDesdeRgba(relleno, w, h);
    if (!mounted || miCarga != _cargaId) {
      imagen.dispose();
      imagenRelleno.dispose();
      return;
    }

    setState(() {
      _imgW = w;
      _imgH = h;
      _imagenLineas = imagen;
      _imagenRelleno = imagenRelleno;
      _esLinea = esLinea;
      _pixelesRelleno = relleno;
      _cargandoImagen = false;
      _versionLienzo++;
    });
  }

  Future<ui.Image> _crearImagenDesdeRgba(Uint8List rgba, int w, int h) {
    final completer = Completer<ui.Image>();
    ui.decodeImageFromPixels(
      rgba,
      w,
      h,
      ui.PixelFormat.rgba8888,
      completer.complete,
    );
    return completer.future;
  }

  Future<void> _tocarLienzo(Offset localPos, Rect imageRect) async {
    if (_fase != _FaseJuego.colorear) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(
            content: Text(
              'Primero arrastra la respuesta correcta a la burbuja para poder pintar.',
            ),
            duration: Duration(seconds: 2),
          ),
        );
      return;
    }

    if (_mostrarTipZoom) {
      setState(() => _mostrarTipZoom = false);
    }

    if (_cargandoImagen || _rellenando) return;
    if (!imageRect.contains(localPos)) return;
    final esLinea = _esLinea;
    final relleno = _pixelesRelleno;
    if (esLinea == null || relleno == null || _imgW == 0 || _imgH == 0) return;

    final px = ((localPos.dx - imageRect.left) / imageRect.width * _imgW)
        .floor()
        .clamp(0, _imgW - 1);
    final py = ((localPos.dy - imageRect.top) / imageRect.height * _imgH)
        .floor()
        .clamp(0, _imgH - 1);

    final startIdx = py * _imgW + px;
    if (esLinea[startIdx] == 1) return;

    final colorObjetivo = _modoBorrador ? Colors.white : _colorActivo.color;
    final newR = (colorObjetivo.r * 255).round().clamp(0, 255);
    final newG = (colorObjetivo.g * 255).round().clamp(0, 255);
    final newB = (colorObjetivo.b * 255).round().clamp(0, 255);

    final oStart = startIdx * 4;
    final oldR = relleno[oStart];
    final oldG = relleno[oStart + 1];
    final oldB = relleno[oStart + 2];

    if (oldR == newR && oldG == newG && oldB == newB) return;

    _rellenando = true;

    final pintados = _floodFillScanline(
      relleno: relleno,
      esLinea: esLinea,
      w: _imgW,
      h: _imgH,
      startX: px,
      startY: py,
      oldR: oldR,
      oldG: oldG,
      oldB: oldB,
      newR: newR,
      newG: newG,
      newB: newB,
    );

    if (pintados == 0) {
      _rellenando = false;
      return;
    }

    final nuevaImagen = await _crearImagenDesdeRgba(relleno, _imgW, _imgH);
    if (!mounted) {
      nuevaImagen.dispose();
      _rellenando = false;
      return;
    }

    _imagenRelleno?.dispose();
    setState(() {
      _imagenRelleno = nuevaImagen;
      if (!_modoBorrador) _toquesPintados++;
      _versionLienzo++;
      _rellenando = false;
    });
  }

  int _floodFillScanline({
    required Uint8List relleno,
    required Uint8List esLinea,
    required int w,
    required int h,
    required int startX,
    required int startY,
    required int oldR,
    required int oldG,
    required int oldB,
    required int newR,
    required int newG,
    required int newB,
  }) {
    final visitado = Uint8List(w * h);

    bool puedeLlenar(int idx) {
      if (visitado[idx] == 1 || esLinea[idx] == 1) return false;
      final o = idx * 4;
      return relleno[o] == oldR &&
          relleno[o + 1] == oldG &&
          relleno[o + 2] == oldB;
    }

    final stack = <int>[startX, startY];
    int total = 0;

    while (stack.isNotEmpty) {
      final y = stack.removeLast();
      var x = stack.removeLast();
      final rowOffset = y * w;

      while (x > 0 && puedeLlenar(rowOffset + x - 1)) {
        x--;
      }

      bool arribaAgregado = false;
      bool abajoAgregado = false;

      while (x < w && puedeLlenar(rowOffset + x)) {
        final idx = rowOffset + x;
        visitado[idx] = 1;
        final o = idx * 4;
        relleno[o] = newR;
        relleno[o + 1] = newG;
        relleno[o + 2] = newB;
        relleno[o + 3] = 255;
        total++;

        if (x > 0 && esLinea[idx - 1] == 1) {
          final ob = (idx - 1) * 4;
          relleno[ob] = newR;
          relleno[ob + 1] = newG;
          relleno[ob + 2] = newB;
        }
        if (x + 1 < w && esLinea[idx + 1] == 1) {
          final ob = (idx + 1) * 4;
          relleno[ob] = newR;
          relleno[ob + 1] = newG;
          relleno[ob + 2] = newB;
        }
        if (y > 0 && esLinea[idx - w] == 1) {
          final ob = (idx - w) * 4;
          relleno[ob] = newR;
          relleno[ob + 1] = newG;
          relleno[ob + 2] = newB;
        }
        if (y + 1 < h && esLinea[idx + w] == 1) {
          final ob = (idx + w) * 4;
          relleno[ob] = newR;
          relleno[ob + 1] = newG;
          relleno[ob + 2] = newB;
        }

        if (y > 0) {
          final arribaOk = puedeLlenar(idx - w);
          if (!arribaAgregado && arribaOk) {
            stack.add(x);
            stack.add(y - 1);
            arribaAgregado = true;
          } else if (arribaAgregado && !arribaOk) {
            arribaAgregado = false;
          }
        }

        if (y + 1 < h) {
          final abajoOk = puedeLlenar(idx + w);
          if (!abajoAgregado && abajoOk) {
            stack.add(x);
            stack.add(y + 1);
            abajoAgregado = true;
          } else if (abajoAgregado && !abajoOk) {
            abajoAgregado = false;
          }
        }

        x++;
      }
    }

    return total;
  }

  Future<void> _limpiarEscena() async {
    final relleno = _pixelesRelleno;
    if (relleno == null || _imgW == 0 || _imgH == 0) return;

    relleno.fillRange(0, relleno.length, 255);
    final nuevaImagen = await _crearImagenDesdeRgba(relleno, _imgW, _imgH);
    if (!mounted) {
      nuevaImagen.dispose();
      return;
    }
    _imagenRelleno?.dispose();
    setState(() {
      _imagenRelleno = nuevaImagen;
      _toquesPintados = 0;
      _versionLienzo++;
    });
  }

  /// Combina el relleno y los contornos negros en un PNG y lo guarda en la galería.
  Future<void> _guardarDibujoEnGaleria() async {
    if (_guardandoImagen) return;
    final relleno = _imagenRelleno;
    final lineas = _imagenLineas;
    if (relleno == null || lineas == null || _imgW == 0 || _imgH == 0) return;

    setState(() => _guardandoImagen = true);

    try {
      var tienePermiso = await Gal.hasPermission();
      if (!tienePermiso) {
        tienePermiso = await Gal.requestPermission();
      }
      if (!tienePermiso) {
        if (mounted) {
          ScaffoldMessenger.of(context)
            ..hideCurrentSnackBar()
            ..showSnackBar(
              const SnackBar(
                content: Text('Se necesita permiso de galería para guardar el dibujo.'),
              ),
            );
        }
        return;
      }

      final recorder = ui.PictureRecorder();
      final canvas = Canvas(recorder);
      final rect = Rect.fromLTWH(0, 0, _imgW.toDouble(), _imgH.toDouble());
      canvas.drawRect(rect, Paint()..color = Colors.white);
      canvas.drawImage(relleno, Offset.zero, Paint());
      canvas.drawImage(lineas, Offset.zero, Paint()..blendMode = BlendMode.multiply);

      final picture = recorder.endRecording();
      final compuesta = await picture.toImage(_imgW, _imgH);
      final byteData = await compuesta.toByteData(format: ui.ImageByteFormat.png);
      compuesta.dispose();

      if (byteData == null) return;

      final nombre =
          'mayitas_${_escenaActual.id}_${DateTime.now().millisecondsSinceEpoch}';
      await Gal.putImageBytes(byteData.buffer.asUint8List(), name: nombre);

      if (mounted) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            const SnackBar(
              backgroundColor: Color(0xFF2E7D32),
              content: Text('¡Dibujo guardado en tu galería!'),
              duration: Duration(seconds: 2),
            ),
          );
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            const SnackBar(
              backgroundColor: Color(0xFFC62828),
              content: Text('No se pudo guardar el dibujo en este dispositivo.'),
            ),
          );
      }
    } finally {
      if (mounted) setState(() => _guardandoImagen = false);
    }
  }

  // ---------- Paleta, zoom y navegación ----------

  void _seleccionarColor(ColorPaleta color) {
    setState(() {
      _colorActivo = color;
      _modoBorrador = false;
    });
    _anunciarColorEnMaya(color);
  }

  void _activarBorrador() {
    setState(() => _modoBorrador = !_modoBorrador);
  }

  void _anunciarColorEnMaya(ColorPaleta color) {
    final audio = color.rutaAudio?.trim() ?? '';
    if (audio.isNotEmpty) {
      AudioService.instance.reproducirPronunciacion(audio);
    }
  }

  void _actualizarEstadoZoom() {
    final escala = _zoomController.value.getMaxScaleOnAxis();
    if ((escala - _escalaActual).abs() > 0.01 && mounted) {
      setState(() => _escalaActual = escala);
    }
  }

  void _aplicarZoomPaso(double factor) {
    if (_mostrarTipZoom) setState(() => _mostrarTipZoom = false);
    final actual = _zoomController.value.getMaxScaleOnAxis();
    final nueva = (actual * factor).clamp(1.0, 4.0);
    if ((nueva - actual).abs() < 0.01) return;

    if (nueva <= 1.01) {
      _restablecerZoom();
      return;
    }

    final cx = _ultimoTamanoLienzo.width / 2;
    final cy = _ultimoTamanoLienzo.height / 2;
    final ratio = nueva / actual;
    final paso = Matrix4.identity()
      ..translateByDouble(cx, cy, 0, 1)
      ..scaleByDouble(ratio, ratio, 1, 1)
      ..translateByDouble(-cx, -cy, 0, 1);

    _zoomController.value = paso.multiplied(_zoomController.value);
  }

  void _restablecerZoom() {
    _zoomController.value = Matrix4.identity();
  }

  void _cambiarEscena(int delta) {
    unawaited(_registrarXpColoreoActualSiAplica());
    _guardarProgresoEscenaActual();
    setState(() {
      _indiceEscena = (_indiceEscena + delta + _escenas.length) % _escenas.length;
    });
    _prepararEscenaActual();
  }

  Future<void> _mostrarDialogoListo() async {
    if (_toquesPintados == 0) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(
            content: Text('Toca primero algunas partes del dibujo para colorearlo.'),
            duration: Duration(seconds: 2),
          ),
        );
      return;
    }

    final yaSumado = _nivelesColoreoSumados.contains(_escenaActual.id);
    final resultadoXp = await _registrarXpColoreoActualSiAplica();
    if (!mounted) return;

    final String lineaXp = yaSumado ? '' : '\n+15 XP';
    final String mensajeNivel =
        (resultadoXp != null && resultadoXp.subioDeNivel)
            ? '\n¡Subiste al nivel ${resultadoXp.nivelNuevo}!'
            : '';

    final esUltimo = _indiceEscena == _escenas.length - 1;
    showDialog(
      context: context,
      builder: (contexto) => AlertDialog(
        backgroundColor: const Color(0xFFF7E0B0),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: const Text(
          '¡Qué bonito te quedó!',
          textAlign: TextAlign.center,
          style: TextStyle(
            color: Color(0xFF59371E),
            fontWeight: FontWeight.bold,
            fontSize: 24,
          ),
        ),
        content: SingleChildScrollView(
          child: Text(
            'Completaste "${_escenaActual.titulo}" '
            '(Nivel ${_indiceEscena + 1} · ${_escenaActual.dificultad}).\n'
            'Puntos acumulados: $_puntos$lineaXp$mensajeNivel',
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 17, color: Color(0xFF3D2918)),
          ),
        ),
        actionsAlignment: MainAxisAlignment.center,
        actions: [
          TextButton.icon(
            onPressed: () {
              Navigator.pop(contexto);
              _guardarDibujoEnGaleria();
            },
            icon: const Icon(Icons.save_alt_rounded),
            label: const Text('Guardar'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(contexto),
            child: const Text('Seguir pintando'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF9B6BE0),
              foregroundColor: Colors.white,
            ),
            onPressed: () {
              Navigator.pop(contexto);
              if (esUltimo) {
                Navigator.pop(context);
              } else {
                _cambiarEscena(1);
              }
            },
            child: Text(esUltimo ? 'Volver al menú' : 'Siguiente nivel'),
          ),
        ],
      ),
    );
  }

  // ---------- Interfaz ----------

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF29452A),
      body: Stack(
        fit: StackFit.expand,
        children: [
          Image.asset(imagenFondo, fit: BoxFit.cover),
          Container(color: Colors.black.withValues(alpha: 0.10)),
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            height: 28,
            child: DecoratedBox(
              decoration: const BoxDecoration(
                image: DecorationImage(
                  image: AssetImage(imagenBorde),
                  fit: BoxFit.fitHeight,
                  repeat: ImageRepeat.repeatX,
                ),
              ),
            ),
          ),
          SafeArea(
            child: LayoutBuilder(
              builder: (context, c) {
                final w = c.maxWidth;
                final h = c.maxHeight;
                final altoEncabezado = h * 0.145;
                final esCompacto = h < 500;
                final flexLienzo = esCompacto ? 73 : 70;
                final flexPanel = 100 - flexLienzo;

                return Padding(
                  padding: EdgeInsets.fromLTRB(
                    w * 0.016,
                    h * 0.016,
                    w * 0.016,
                    h * (esCompacto ? 0.04 : 0.05),
                  ),
                  child: Column(
                    children: [
                      _encabezado(altoEncabezado),
                      SizedBox(height: h * 0.014),
                      Expanded(
                        child: Row(
                          children: [
                            Expanded(flex: flexLienzo, child: _panelLienzo()),
                            SizedBox(width: w * 0.014),
                            Expanded(
                              flex: flexPanel,
                              child: _fase == _FaseJuego.dialogo
                                  ? _panelRespuestas()
                                  : _panelPaleta(),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _encabezado(double alto) {
    final tituloEncabezado = _fase == _FaseJuego.colorear
        ? '¡Pintemos el dibujo! · ${_escenaActual.titulo}'
        : _escenaActual.titulo;

    return Container(
      height: alto,
      padding: EdgeInsets.symmetric(horizontal: alto * 0.14),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFFE0BE86), Color(0xFFC9A56F), Color(0xFFB0874B)],
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
        ),
        borderRadius: BorderRadius.circular(alto * 0.25),
        border: Border.all(color: const Color(0xFF7A5327), width: 3),
        boxShadow: const [
          BoxShadow(color: Colors.black45, blurRadius: 10, offset: Offset(0, 4)),
        ],
      ),
      child: Row(
        children: [
          InkWell(
            onTap: () => Navigator.pop(context),
            customBorder: const CircleBorder(),
            child: Container(
              width: alto * 0.7,
              height: alto * 0.7,
              decoration: BoxDecoration(
                color: const Color(0xFF3B2A1A),
                shape: BoxShape.circle,
                border: Border.all(color: const Color(0xFFFFD98A), width: 1.5),
              ),
              child: Icon(
                Icons.arrow_back_rounded,
                color: const Color(0xFFFFE3A2),
                size: alto * 0.42,
              ),
            ),
          ),
          SizedBox(width: alto * 0.14),
          Container(
            padding: EdgeInsets.symmetric(
              horizontal: alto * 0.2,
              vertical: alto * 0.08,
            ),
            decoration: BoxDecoration(
              color: const Color(0xFF9B6BE0),
              borderRadius: BorderRadius.circular(alto * 0.22),
              border: Border.all(color: const Color(0xFFE3D4F7), width: 1.8),
            ),
            child: Text(
              'Nivel ${_indiceEscena + 1}/${_escenas.length} · ${_escenaActual.dificultad}',
              style: TextStyle(
                color: Colors.white,
                fontSize: alto * 0.24,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Container(
              padding: EdgeInsets.symmetric(
                horizontal: alto * 0.18,
                vertical: alto * 0.06,
              ),
              decoration: BoxDecoration(
                color: const Color(0xFFFFF8E7),
                borderRadius: BorderRadius.circular(alto * 0.2),
                border: Border.all(color: const Color(0xFF8A6238), width: 2),
              ),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  tituloEncabezado,
                  style: TextStyle(
                    color: const Color(0xFF3D2918),
                    fontSize: alto * 0.34,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: 10),
          // Contador de puntos con estrella (igual a los otros juegos)
          Container(
            padding: EdgeInsets.symmetric(
              horizontal: alto * 0.18,
              vertical: alto * 0.08,
            ),
            decoration: BoxDecoration(
              color: const Color(0xFF3B2A1A),
              borderRadius: BorderRadius.circular(alto * 0.2),
              border: Border.all(color: const Color(0xFFFFD98A), width: 1.5),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.star_rounded, color: Colors.amber, size: alto * 0.38),
                SizedBox(width: alto * 0.05),
                Text(
                  '$_puntos',
                  style: TextStyle(
                    fontSize: alto * 0.28,
                    fontWeight: FontWeight.bold,
                    color: const Color(0xFFFFE3A2),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          _botonCircularEncabezado(
            alto: alto,
            icono: Icons.chevron_left_rounded,
            tooltip: 'Nivel anterior',
            onTap: () => _cambiarEscena(-1),
          ),
          const SizedBox(width: 6),
          _botonCircularEncabezado(
            alto: alto,
            icono: Icons.chevron_right_rounded,
            tooltip: 'Siguiente nivel',
            onTap: () => _cambiarEscena(1),
          ),
        ],
      ),
    );
  }

  Widget _botonCircularEncabezado({
    required double alto,
    required IconData icono,
    required String tooltip,
    required VoidCallback onTap,
  }) {
    return Tooltip(
      message: tooltip,
      child: InkWell(
        onTap: onTap,
        customBorder: const CircleBorder(),
        child: Container(
          width: alto * 0.62,
          height: alto * 0.62,
          decoration: BoxDecoration(
            color: const Color(0xFF3B2A1A),
            shape: BoxShape.circle,
            border: Border.all(color: const Color(0xFFFFD98A), width: 1.5),
          ),
          child: Icon(icono, color: const Color(0xFFFFE3A2), size: alto * 0.38),
        ),
      ),
    );
  }

  Rect _calcularRectImagen(Size area) {
    if (_imgW == 0 || _imgH == 0) return Offset.zero & area;
    final fitted = applyBoxFit(
      BoxFit.contain,
      Size(_imgW.toDouble(), _imgH.toDouble()),
      area,
    );
    return Alignment.center.inscribe(fitted.destination, Offset.zero & area);
  }

  Widget _panelLienzo() {
    final puedeZoom = _fase == _FaseJuego.colorear;

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: const Color(0xFF8A6238), width: 4),
        boxShadow: const [
          BoxShadow(color: Colors.black38, blurRadius: 8, offset: Offset(0, 4)),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(20),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final sizeLienzo = Size(constraints.maxWidth, constraints.maxHeight);
            _ultimoTamanoLienzo = sizeLienzo;
            final rectImagen = _calcularRectImagen(sizeLienzo);
            final tamanoZoom = (sizeLienzo.height * 0.13).clamp(34.0, 48.0);

            return Stack(
              fit: StackFit.expand,
              children: [
                if (_cargandoImagen)
                  const Center(
                    child: CircularProgressIndicator(
                      color: Color(0xFF9B6BE0),
                    ),
                  )
                else
                  InteractiveViewer(
                    transformationController: _zoomController,
                    minScale: 1.0,
                    maxScale: 4.0,
                    scaleEnabled: puedeZoom,
                    panEnabled: puedeZoom,
                    boundaryMargin: const EdgeInsets.all(24),
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTapUp: (detalles) =>
                              _tocarLienzo(detalles.localPosition, rectImagen),
                          child: CustomPaint(
                            painter: _PintorCubeta(
                              imagenRelleno: _imagenRelleno,
                              imagenLineas: _imagenLineas,
                              rectDestino: rectImagen,
                              version: _versionLienzo,
                            ),
                          ),
                        ),
                        // Burbuja 1: siempre visible con botón de audio
                        _widgetBurbujaLlena(
                          _escenaActual.burbujaInicial,
                          rectImagen,
                        ),
                        // Burbuja 2: DragTarget vacío en Fase 1, llena tras acertar
                        if (_respuestaAcertada)
                          _widgetBurbujaLlena(
                            _escenaActual.burbujaRespuesta,
                            rectImagen,
                          )
                        else
                          _widgetBurbujaDestino(
                            _escenaActual.burbujaRespuesta,
                            rectImagen,
                          ),
                      ],
                    ),
                  ),

                // Sugerencia temporal (~3s) de zoom al entrar a pintar
                if (!_cargandoImagen && puedeZoom)
                  Positioned(
                    left: 14,
                    bottom: 14,
                    child: IgnorePointer(
                      child: AnimatedOpacity(
                        duration: const Duration(milliseconds: 350),
                        opacity: _mostrarTipZoom ? 1.0 : 0.0,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 9,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFF3B2A1A).withValues(alpha: 0.92),
                            borderRadius: BorderRadius.circular(18),
                            border: Border.all(
                              color: const Color(0xFFFFD98A),
                              width: 2,
                            ),
                            boxShadow: const [
                              BoxShadow(
                                color: Colors.black26,
                                blurRadius: 6,
                                offset: Offset(0, 3),
                              ),
                            ],
                          ),
                          child: const Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.pinch_rounded,
                                color: Color(0xFFFFE3A2),
                                size: 22,
                              ),
                              SizedBox(width: 8),
                              Text(
                                'Pellizca con 2 dedos o usa + / - para acercar',
                                style: TextStyle(
                                  color: Color(0xFFFFF8E7),
                                  fontSize: 15,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),

                // Botones de zoom (-, +, 100%) proporcionados al tamaño del lienzo
                if (!_cargandoImagen && puedeZoom)
                  Positioned(
                    right: 8,
                    bottom: 8,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        _botonZoom(
                          icono: Icons.remove_rounded,
                          tooltip: 'Alejar',
                          habilitado: _estaConZoom,
                          tamano: tamanoZoom,
                          onTap: () => _aplicarZoomPaso(1 / 1.4),
                        ),
                        const SizedBox(width: 6),
                        _botonZoom(
                          icono: Icons.add_rounded,
                          tooltip: 'Acercar',
                          habilitado: _escalaActual < 3.9,
                          tamano: tamanoZoom,
                          onTap: () => _aplicarZoomPaso(1.4),
                        ),
                        if (_estaConZoom) ...[
                          const SizedBox(width: 6),
                          ElevatedButton.icon(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFF3B2A1A),
                              foregroundColor: const Color(0xFFFFE3A2),
                              minimumSize: Size(0, tamanoZoom),
                              padding: EdgeInsets.symmetric(
                                horizontal: tamanoZoom * 0.28,
                                vertical: 6,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14),
                                side: const BorderSide(
                                  color: Color(0xFFFFD98A),
                                  width: 1.8,
                                ),
                              ),
                            ),
                            onPressed: _restablecerZoom,
                            icon: Icon(
                              Icons.zoom_out_map_rounded,
                              size: tamanoZoom * 0.44,
                            ),
                            label: Text(
                              '100%',
                              style: TextStyle(
                                fontSize: (tamanoZoom * 0.32).clamp(12.0, 15.0),
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _botonZoom({
    required IconData icono,
    required String tooltip,
    required bool habilitado,
    required double tamano,
    required VoidCallback onTap,
  }) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: habilitado
            ? const Color(0xFF3B2A1A)
            : const Color(0xFF3B2A1A).withValues(alpha: 0.45),
        borderRadius: BorderRadius.circular(14),
        elevation: habilitado ? 4 : 0,
        child: InkWell(
          onTap: habilitado ? onTap : null,
          borderRadius: BorderRadius.circular(14),
          child: Container(
            width: tamano,
            height: tamano,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: const Color(0xFFFFD98A)
                    .withValues(alpha: habilitado ? 1 : 0.45),
                width: 1.8,
              ),
            ),
            child: Icon(
              icono,
              color: const Color(0xFFFFE3A2)
                  .withValues(alpha: habilitado ? 1 : 0.5),
              size: tamano * 0.58,
            ),
          ),
        ),
      ),
    );
  }

  /// Burbuja con texto maya + español y botón de audio (🔊).
  Widget _widgetBurbujaLlena(BurbujaDialogo b, Rect imgRect) {
    final left = imgRect.left + imgRect.width * b.fx;
    final top = imgRect.top + imgRect.height * b.fy;
    final width = imgRect.width * b.fw;
    final height = imgRect.height * b.fh;
    final tailTipLocalX = (imgRect.left + imgRect.width * b.tx) - left;
    final tailExtraH = (imgRect.top + imgRect.height * b.ty) - (top + height);
    final tailHeight = tailExtraH.clamp(8.0, 28.0);
    final padH = (width * 0.045).clamp(5.0, 12.0);
    final padV = (height * 0.08).clamp(3.0, 8.0);
    final tamanoAudio = (height * 0.40).clamp(22.0, 42.0);
    final anchoTexto = (width - padH * 2 - tamanoAudio - 8).clamp(36.0, width);

    return Positioned(
      left: left,
      top: top,
      width: width,
      height: height + tailHeight,
      child: CustomPaint(
        painter: _PintorBurbuja(
          colorBorde: b.colorBorde,
          colorFondo: const Color(0xFFFFFBF1),
          tailTipX: tailTipLocalX,
          bodyHeight: height,
        ),
        child: Padding(
          padding: EdgeInsets.fromLTRB(padH, padV, padH, tailHeight + padV),
          child: Row(
            children: [
              // Botón de audio en la burbuja
              InkWell(
                onTap: () => _reproducirAudioTexto(
                  b.maya,
                  b.espanol,
                  rutaAudio: b.rutaAudio,
                ),
                customBorder: const CircleBorder(),
                child: Container(
                  width: tamanoAudio,
                  height: tamanoAudio,
                  decoration: BoxDecoration(
                    color: b.colorBorde.withValues(alpha: 0.16),
                    shape: BoxShape.circle,
                    border: Border.all(color: b.colorBorde, width: 1.8),
                  ),
                  child: Icon(
                    Icons.volume_up_rounded,
                    color: b.colorBorde,
                    size: tamanoAudio * 0.60,
                  ),
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Center(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: ConstrainedBox(
                      constraints: BoxConstraints(maxWidth: anchoTexto),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            b.maya,
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: (height * 0.25).clamp(11.0, 26.0),
                              fontWeight: FontWeight.w900,
                              color: const Color(0xFF372414),
                              height: 1.08,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            b.espanol,
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: (height * 0.165).clamp(9.0, 18.0),
                              fontWeight: FontWeight.w700,
                              color: const Color(0xFF7A5B3A),
                              height: 1.08,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Burbuja vacía destino donde el niño suelta la respuesta arrastrada.
  Widget _widgetBurbujaDestino(BurbujaDialogo b, Rect imgRect) {
    final left = imgRect.left + imgRect.width * b.fx;
    final top = imgRect.top + imgRect.height * b.fy;
    final width = imgRect.width * b.fw;
    final height = imgRect.height * b.fh;
    final tailTipLocalX = (imgRect.left + imgRect.width * b.tx) - left;
    final tailExtraH = (imgRect.top + imgRect.height * b.ty) - (top + height);
    final tailHeight = tailExtraH.clamp(8.0, 28.0);
    final padH = (width * 0.05).clamp(6.0, 12.0);
    final padV = (height * 0.08).clamp(3.0, 8.0);

    return Positioned(
      left: left,
      top: top,
      width: width,
      height: height + tailHeight,
      child: DragTarget<OpcionRespuesta>(
        onWillAcceptWithDetails: (_) => !_respuestaAcertada,
        onAcceptWithDetails: (detalles) =>
            _evaluarRespuestaSoltada(detalles.data),
        builder: (context, candidatas, _) {
          final encima = candidatas.isNotEmpty;
          final colorBorde = _errorReciente
              ? const Color(0xFFD32F2F)
              : encima
                  ? const Color(0xFF3C9A2E)
                  : b.colorBorde;
          final colorFondo = _errorReciente
              ? const Color(0xFFFFEBEE)
              : encima
                  ? const Color(0xFFE8F5E9)
                  : const Color(0xFFF3ECFC);

          return AnimatedScale(
            duration: const Duration(milliseconds: 160),
            scale: encima ? 1.04 : 1.0,
            child: CustomPaint(
              painter: _PintorBurbuja(
                colorBorde: colorBorde,
                colorFondo: colorFondo,
                tailTipX: tailTipLocalX,
                bodyHeight: height,
              ),
              child: Padding(
                padding: EdgeInsets.fromLTRB(padH, padV, padH, tailHeight + padV),
                child: Center(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          encima
                              ? Icons.download_done_rounded
                              : Icons.touch_app_rounded,
                          color: colorBorde,
                          size: (height * 0.28).clamp(16.0, 30.0),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          encima
                              ? '¡Suelta aquí!'
                              : 'Arrastra aquí\nla respuesta',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: (height * 0.18).clamp(10.5, 19.0),
                            fontWeight: FontWeight.bold,
                            color: colorBorde,
                            height: 1.1,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  // ---------- Panel derecho Fase 1: Caja de respuestas arrastrables ----------

  Widget _panelRespuestas() {
    return LayoutBuilder(
      builder: (context, panelConstraints) {
        final panelH = panelConstraints.maxHeight;
        final padPanel = (panelH * 0.025).clamp(8.0, 16.0);
        final tituloHeader = (panelH * 0.044).clamp(15.0, 26.0);
        final subHeader = (panelH * 0.028).clamp(10.5, 17.0);
        final pieSize = (panelH * 0.027).clamp(10.5, 16.0);
        final sepTarjeta = (panelH * 0.012).clamp(3.0, 8.0);

        return Container(
          padding: EdgeInsets.all(padPanel),
          decoration: BoxDecoration(
            color: const Color(0xFFFDF0D5),
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: const Color(0xFF8A6238), width: 4),
            boxShadow: const [
              BoxShadow(color: Colors.black38, blurRadius: 8, offset: Offset(0, 4)),
            ],
          ),
          child: Column(
            children: [
              Container(
                width: double.infinity,
                padding: EdgeInsets.symmetric(
                  horizontal: padPanel,
                  vertical: (panelH * 0.016).clamp(5.0, 12.0),
                ),
                decoration: BoxDecoration(
                  color: const Color(0xFF9B6BE0).withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: const Color(0xFF9B6BE0), width: 2.2),
                ),
                child: Column(
                  children: [
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        'Caja de respuestas',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: tituloHeader,
                          fontWeight: FontWeight.w900,
                          color: const Color(0xFF3D2918),
                        ),
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Escucha y arrastra la correcta a la burbuja',
                      textAlign: TextAlign.center,
                      maxLines: 2,
                      style: TextStyle(
                        fontSize: subHeader,
                        fontWeight: FontWeight.w700,
                        color: const Color(0xFF6B4C2E),
                      ),
                    ),
                  ],
                ),
              ),
              SizedBox(height: (panelH * 0.018).clamp(5.0, 12.0)),
              Expanded(
                child: Column(
                  children: [
                    for (final opcion in _opcionesBarajadas)
                      Expanded(
                        child: Padding(
                          padding: EdgeInsets.symmetric(vertical: sepTarjeta),
                          child: _tarjetaRespuestaArrastrable(opcion),
                        ),
                      ),
                  ],
                ),
              ),
              SizedBox(height: (panelH * 0.01).clamp(3.0, 8.0)),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    Icons.lock_outline_rounded,
                    size: pieSize * 1.2,
                    color: const Color(0xFF7A5B3A),
                  ),
                  const SizedBox(width: 6),
                  Flexible(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        'Completa el diálogo para pintar',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: pieSize,
                          fontWeight: FontWeight.bold,
                          color: const Color(0xFF7A5B3A),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _tarjetaRespuestaArrastrable(OpcionRespuesta opcion) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final cardH = constraints.maxHeight.isFinite
            ? constraints.maxHeight
            : 72.0;
        final cardW = constraints.maxWidth.isFinite
            ? constraints.maxWidth
            : 220.0;
        final padH = (cardW * 0.045).clamp(8.0, 16.0);
        final padV = (cardH * 0.08).clamp(3.0, 12.0);
        final audioSize = (cardH * 0.54).clamp(26.0, 56.0);
        final mayaSize = (cardH * 0.25).clamp(13.0, 29.0);
        final espSize = (cardH * 0.18).clamp(10.0, 21.0);
        final dragIconSize = (cardH * 0.28).clamp(16.0, 28.0);
        final anchoTexto = (cardW - padH * 2 - audioSize - dragIconSize - 18)
            .clamp(60.0, cardW);

        Widget cuerpoTarjeta({bool flotando = false}) {
          return Material(
            color: Colors.transparent,
            child: Container(
              padding: EdgeInsets.symmetric(horizontal: padH, vertical: padV),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(
                  color: flotando
                      ? const Color(0xFF9B6BE0)
                      : const Color(0xFF8A6238),
                  width: flotando ? 3 : 2.2,
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: flotando ? 0.28 : 0.14),
                    blurRadius: flotando ? 10 : 5,
                    offset: Offset(0, flotando ? 5 : 2),
                  ),
                ],
              ),
              child: Row(
                children: [
                  InkWell(
                    onTap: () => _reproducirAudioTexto(
                      opcion.maya,
                      opcion.espanol,
                      rutaAudio: opcion.rutaAudio,
                    ),
                    customBorder: const CircleBorder(),
                    child: Container(
                      width: audioSize,
                      height: audioSize,
                      decoration: BoxDecoration(
                        color: const Color(0xFF9B6BE0).withValues(alpha: 0.16),
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: const Color(0xFF9B6BE0),
                          width: 2,
                        ),
                      ),
                      child: Icon(
                        Icons.volume_up_rounded,
                        color: const Color(0xFF7448B8),
                        size: audioSize * 0.56,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: ConstrainedBox(
                          constraints: BoxConstraints(maxWidth: anchoTexto),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                opcion.maya,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: mayaSize,
                                  fontWeight: FontWeight.w900,
                                  color: const Color(0xFF3D2918),
                                  height: 1.08,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                opcion.espanol,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: espSize,
                                  fontWeight: FontWeight.w700,
                                  color: const Color(0xFF7A5B3A),
                                  height: 1.08,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                  Icon(
                    Icons.drag_indicator_rounded,
                    color: const Color(0xFFB0874B),
                    size: dragIconSize,
                  ),
                ],
              ),
            ),
          );
        }

        return Draggable<OpcionRespuesta>(
          data: opcion,
          feedback: SizedBox(
            width: constraints.maxWidth,
            height: constraints.maxHeight,
            child: cuerpoTarjeta(flotando: true),
          ),
          childWhenDragging: Opacity(
            opacity: 0.35,
            child: cuerpoTarjeta(),
          ),
          child: cuerpoTarjeta(),
        );
      },
    );
  }

  // ---------- Panel derecho Fase 2: Paleta deslizable + botones grandes ----------

  Widget _panelPaleta() {
    return LayoutBuilder(
      builder: (context, panelConstraints) {
        final panelH = panelConstraints.maxHeight;
        final padPanel = (panelH * 0.022).clamp(7.0, 14.0);
        final sep = (panelH * 0.015).clamp(5.0, 10.0);
        final circuloHeader = (panelH * 0.068).clamp(28.0, 44.0);
        final mayaHeader = (panelH * 0.042).clamp(17.0, 26.0);
        final subHeader = (panelH * 0.025).clamp(11.0, 16.0);
        final audioHeader = (panelH * 0.070).clamp(30.0, 44.0);
        final btnH = (panelH * 0.088).clamp(34.0, 52.0);
        final btnFont = (panelH * 0.030).clamp(13.0, 18.0);
        final btnIcon = (panelH * 0.038).clamp(17.0, 24.0);

        return Container(
          padding: EdgeInsets.all(padPanel),
          decoration: BoxDecoration(
            color: const Color(0xFFFDF0D5),
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: const Color(0xFF8A6238), width: 4),
            boxShadow: const [
              BoxShadow(color: Colors.black38, blurRadius: 8, offset: Offset(0, 4)),
            ],
          ),
          child: Column(
            children: [
              // Tarjeta del color seleccionado con botón de audio tocable
              Container(
                width: double.infinity,
                padding: EdgeInsets.symmetric(
                  horizontal: padPanel,
                  vertical: (panelH * 0.014).clamp(5.0, 10.0),
                ),
                decoration: BoxDecoration(
                  color: _modoBorrador
                      ? const Color(0xFFEFECE6)
                      : _colorActivo.color.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: _modoBorrador
                        ? const Color(0xFF8A6238)
                        : _colorActivo.colorBorde,
                    width: 2.5,
                  ),
                ),
                child: Row(
                  children: [
                    Container(
                      width: circuloHeader,
                      height: circuloHeader,
                      decoration: BoxDecoration(
                        color: _modoBorrador ? Colors.white : _colorActivo.color,
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: const Color(0xFF3D2918),
                          width: 2,
                        ),
                      ),
                      child: _modoBorrador
                          ? Icon(
                              Icons.cleaning_services_rounded,
                              size: circuloHeader * 0.54,
                              color: const Color(0xFF3D2918),
                            )
                          : null,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerLeft,
                            child: Text(
                              _modoBorrador ? 'Borrador' : _colorActivo.maya,
                              style: TextStyle(
                                fontSize: mayaHeader,
                                fontWeight: FontWeight.w900,
                                color: const Color(0xFF3D2918),
                              ),
                            ),
                          ),
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerLeft,
                            child: Text(
                              _modoBorrador
                                  ? 'Quitar color'
                                  : 'Maya · ${_colorActivo.espanol}',
                              style: TextStyle(
                                fontSize: subHeader,
                                fontWeight: FontWeight.w700,
                                color: const Color(0xFF6B4C2E),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (!_modoBorrador)
                      InkWell(
                        onTap: () => _reproducirAudioTexto(
                          _colorActivo.maya,
                          _colorActivo.espanol,
                          rutaAudio: _colorActivo.rutaAudio,
                        ),
                        customBorder: const CircleBorder(),
                        child: Container(
                          width: audioHeader,
                          height: audioHeader,
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.85),
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: _colorActivo.colorBorde,
                              width: 1.8,
                            ),
                          ),
                          child: Icon(
                            Icons.volume_up_rounded,
                            color: _colorActivo.colorBorde,
                            size: audioHeader * 0.60,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              SizedBox(height: sep),
              // Cuadrícula deslizable con los 17 colores oficiales del vocabulario
              Expanded(
                child: Scrollbar(
                  controller: _scrollPaleta,
                  thumbVisibility: true,
                  radius: const Radius.circular(8),
                  child: GridView.builder(
                    controller: _scrollPaleta,
                    clipBehavior: Clip.hardEdge,
                    padding: const EdgeInsets.fromLTRB(3, 3, 8, 3),
                    gridDelegate:
                        const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 2,
                      mainAxisSpacing: 6,
                      crossAxisSpacing: 6,
                      childAspectRatio: 2.35,
                    ),
                    itemCount: _paletaColores.length,
                    itemBuilder: (context, index) =>
                        _botonColor(_paletaColores[index]),
                  ),
                ),
              ),
              SizedBox(height: sep),
              // Fila 1 de botones grandes: Borrar y Limpiar
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        backgroundColor: _modoBorrador
                            ? const Color(0xFF3B2A1A)
                            : Colors.white,
                        foregroundColor: _modoBorrador
                            ? const Color(0xFFFFE3A2)
                            : const Color(0xFF3D2918),
                        side: const BorderSide(
                          color: Color(0xFF8A6238),
                          width: 2.2,
                        ),
                        minimumSize: Size(0, btnH),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 6,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      onPressed: _activarBorrador,
                      icon: Icon(Icons.auto_fix_normal_rounded, size: btnIcon),
                      label: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          'Borrar',
                          style: TextStyle(
                            fontSize: btnFont,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        backgroundColor: Colors.white,
                        foregroundColor: const Color(0xFF3D2918),
                        side: const BorderSide(
                          color: Color(0xFF8A6238),
                          width: 2.2,
                        ),
                        minimumSize: Size(0, btnH),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 6,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      onPressed: _limpiarEscena,
                      icon: Icon(Icons.refresh_rounded, size: btnIcon),
                      label: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          'Limpiar',
                          style: TextStyle(
                            fontSize: btnFont,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              SizedBox(height: sep),
              // Fila 2 de botones grandes: Guardar en galería + ¡Listo!
              Row(
                children: [
                  Expanded(
                    flex: 4,
                    child: ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF00897B),
                        foregroundColor: Colors.white,
                        minimumSize: Size(0, btnH),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 6,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      onPressed:
                          _guardandoImagen ? null : _guardarDibujoEnGaleria,
                      icon: _guardandoImagen
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : Icon(Icons.save_alt_rounded, size: btnIcon),
                      label: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          'Guardar',
                          style: TextStyle(
                            fontSize: btnFont,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    flex: 5,
                    child: ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF9B6BE0),
                        foregroundColor: Colors.white,
                        minimumSize: Size(0, btnH),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 6,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      onPressed: _mostrarDialogoListo,
                      icon: Icon(Icons.check_circle_rounded, size: btnIcon),
                      label: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          '¡Listo!',
                          style: TextStyle(
                            fontSize: (btnFont * 1.12).clamp(14.0, 20.0),
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _botonColor(ColorPaleta item) {
    final seleccionado = !_modoBorrador && _colorActivo.id == item.id;

    return LayoutBuilder(
      builder: (context, constraints) {
        final tileH = constraints.maxHeight;
        final circuloSize = (tileH * 0.50).clamp(20.0, 36.0);
        final mayaSize = (tileH * 0.28).clamp(13.0, 22.0);
        final espSize = (tileH * 0.21).clamp(10.5, 16.0);

        return GestureDetector(
          onTap: () => _seleccionarColor(item),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 160),
            padding: EdgeInsets.symmetric(
              horizontal: (constraints.maxWidth * 0.06).clamp(6.0, 12.0),
              vertical: (tileH * 0.08).clamp(3.0, 8.0),
            ),
            decoration: BoxDecoration(
              color: seleccionado ? Colors.white : const Color(0xFFFFF8EA),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: seleccionado ? item.colorBorde : const Color(0xFFD5BE98),
                width: seleccionado ? 3 : 1.8,
              ),
              boxShadow: seleccionado
                  ? [
                      BoxShadow(
                        color: item.colorBorde.withValues(alpha: 0.25),
                        blurRadius: 4,
                        offset: const Offset(0, 1),
                      ),
                    ]
                  : null,
            ),
            child: Row(
              children: [
                Container(
                  width: circuloSize,
                  height: circuloSize,
                  decoration: BoxDecoration(
                    color: item.color,
                    shape: BoxShape.circle,
                    border: Border.all(color: item.colorBorde, width: 2),
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Flexible(
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerLeft,
                          child: Text(
                            item.maya,
                            style: TextStyle(
                              fontSize: mayaSize,
                              fontWeight: FontWeight.bold,
                              color: const Color(0xFF3D2918),
                              height: 1.05,
                            ),
                          ),
                        ),
                      ),
                      Flexible(
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerLeft,
                          child: Text(
                            item.espanol,
                            style: TextStyle(
                              fontSize: espSize,
                              color: const Color(0xFF7A5B3A),
                              fontWeight: FontWeight.w600,
                              height: 1.05,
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
        );
      },
    );
  }
}

/// Dibuja la capa de relleno debajo y el contorno negro original arriba en modo
/// Multiply para mantener líneas y ojos nítidos sin bordes dentados.
class _PintorCubeta extends CustomPainter {
  final ui.Image? imagenRelleno;
  final ui.Image? imagenLineas;
  final Rect rectDestino;
  final int version;

  const _PintorCubeta({
    required this.imagenRelleno,
    required this.imagenLineas,
    required this.rectDestino,
    required this.version,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final relleno = imagenRelleno;
    final lineas = imagenLineas;
    if (relleno == null || lineas == null) return;

    final src = Rect.fromLTWH(
      0,
      0,
      relleno.width.toDouble(),
      relleno.height.toDouble(),
    );

    canvas.drawImageRect(
      relleno,
      src,
      rectDestino,
      Paint()..filterQuality = FilterQuality.medium,
    );

    canvas.drawImageRect(
      lineas,
      src,
      rectDestino,
      Paint()
        ..blendMode = BlendMode.multiply
        ..filterQuality = FilterQuality.medium,
    );
  }

  @override
  bool shouldRepaint(covariant _PintorCubeta oldDelegate) {
    return oldDelegate.version != version ||
        oldDelegate.rectDestino != rectDestino;
  }
}

/// Dibuja la burbuja de diálogo redondeada con piquito apuntando al personaje.
class _PintorBurbuja extends CustomPainter {
  final Color colorBorde;
  final Color colorFondo;
  final double tailTipX;
  final double bodyHeight;

  const _PintorBurbuja({
    required this.colorBorde,
    required this.colorFondo,
    required this.tailTipX,
    required this.bodyHeight,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final rect = RRect.fromRectAndRadius(
      Rect.fromLTWH(0, 0, size.width, bodyHeight),
      const Radius.circular(18),
    );

    final baseCenter =
        tailTipX.clamp(22.0, (size.width - 22.0).clamp(22.0, size.width));
    final tailPath = Path()
      ..moveTo(baseCenter - 10, bodyHeight - 2)
      ..lineTo(baseCenter + 10, bodyHeight - 2)
      ..lineTo(tailTipX.clamp(8.0, size.width - 8.0), size.height)
      ..close();

    final shadowPaint = Paint()
      ..color = Colors.black.withValues(alpha: 0.14)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4);
    canvas.drawRRect(rect.shift(const Offset(0, 3)), shadowPaint);

    final fillPaint = Paint()..color = colorFondo;
    final borderPaint = Paint()
      ..style = PaintingStyle.stroke
      ..color = colorBorde
      ..strokeWidth = 2.8;

    canvas.drawPath(tailPath, fillPaint);
    canvas.drawPath(tailPath, borderPaint);

    canvas.drawRRect(rect, fillPaint);
    canvas.drawRRect(rect, borderPaint);

    final coverPath = Path()
      ..moveTo(baseCenter - 8, bodyHeight - 3)
      ..lineTo(baseCenter + 8, bodyHeight - 3)
      ..lineTo(tailTipX.clamp(8.0, size.width - 8.0), size.height - 3)
      ..close();
    canvas.drawPath(coverPath, fillPaint);
  }

  @override
  bool shouldRepaint(covariant _PintorBurbuja oldDelegate) {
    return oldDelegate.colorBorde != colorBorde ||
        oldDelegate.colorFondo != colorFondo ||
        oldDelegate.tailTipX != tailTipX ||
        oldDelegate.bodyHeight != bodyHeight;
  }
}

/// Estado guardado de un nivel para conservar diálogo y dibujo al navegar.
class _ProgresoEscena {
  final _FaseJuego fase;
  final bool respuestaAcertada;
  final List<OpcionRespuesta> opcionesBarajadas;
  final int imgW;
  final int imgH;
  final ui.Image? imagenLineas;
  final ui.Image? imagenRelleno;
  final Uint8List? esLinea;
  final Uint8List? pixelesRelleno;
  final int toquesPintados;

  const _ProgresoEscena({
    required this.fase,
    required this.respuestaAcertada,
    required this.opcionesBarajadas,
    required this.imgW,
    required this.imgH,
    required this.imagenLineas,
    required this.imagenRelleno,
    required this.esLinea,
    required this.pixelesRelleno,
    required this.toquesPintados,
  });
}
