import 'dart:async';

import 'package:Mayitas/Services/audio_service.dart';
import 'package:audioplayers/audioplayers.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Modelo de una palabra del diccionario proveniente de `Vocabulario/<Categoria>/<Palabra>`.
class PalabraDiccionario {
  final String id;
  final String clave;
  final String categoriaClave;
  final String categoriaNombre;
  final String maya;
  final String traduccion;
  final String pronunciacion;
  final String imagen;
  final String audio;

  const PalabraDiccionario({
    required this.id,
    required this.clave,
    required this.categoriaClave,
    required this.categoriaNombre,
    required this.maya,
    required this.traduccion,
    required this.pronunciacion,
    required this.imagen,
    required this.audio,
  });

  bool get tieneImagen => imagen.trim().isNotEmpty;
  bool get tieneAudio => audio.trim().isNotEmpty;
  bool get tienePronunciacion => pronunciacion.trim().isNotEmpty;
}

class _EstiloCategoria {
  final Color primario;
  final Color secundario;
  final Color fondoSuave;
  final IconData icono;

  const _EstiloCategoria({
    required this.primario,
    required this.secundario,
    required this.fondoSuave,
    required this.icono,
  });
}

/// Pantalla del módulo de Diccionario Maya.
///
/// - Lee dinámicamente todas las categorías y palabras de `Vocabulario` en
///   Firebase Realtime Database (con respaldo local si no hay conexión).
/// - Muestra cada palabra con todos sus atributos (`Maya`, `Traducción`,
///   `Pronunciación`, `Imagen`, `Audio` y `Categoría`).
/// - Presenta las imágenes sin fondo (PNG/WebP transparentes) sobre un escenario
///   luminoso con `BoxFit.contain` para resaltar su silueta sin recortes.
/// - Reproduce los audios de pronunciación (URL HTTP/HTTPS, rutas `gs://` de
///   Firebase Storage o assets locales), pausando temporalmente la música de
///   fondo para que la pronunciación se escuche con claridad.
class PantallaDiccionario extends StatefulWidget {
  const PantallaDiccionario({super.key});

  @override
  State<PantallaDiccionario> createState() => _PantallaDiccionarioState();
}

class _PantallaDiccionarioState extends State<PantallaDiccionario> {
  // ---------- Assets y paleta Mayitas ----------
  static const String _imagenFondo = 'assets/Fondos/FondoJuego.png';
  static const String _imagenBorde = 'assets/Fondos/borde.png';

  static const Color _maderaOscura = Color(0xFF3B2A1A);
  static const Color _maderaBorde = Color(0xFF7A5327);
  static const Color _pergamino = Color(0xFFFFF6E2);
  static const Color _pergaminoClaro = Color(0xFFFFFBF2);
  static const Color _pergaminoBorde = Color(0xFFC49A61);
  static const Color _textoOscuro = Color(0xFF3D2918);
  static const Color _textoSecundario = Color(0xFF7A5327);
  static const Color _dorado = Color(0xFFFFD98A);
  static const Color _coral = Color(0xFFFF7A59);
  static const Color _coralOscuro = Color(0xFFD05636);

  static const String _todasClave = '__TODAS__';

  // Orden numérico para ordenar correctamente la categoría de Números.
  static const Map<String, int> _ordenNumeros = {
    'uno': 1,
    'dos': 2,
    'tres': 3,
    'cuatro': 4,
    'cinco': 5,
    'seis': 6,
    'siete': 7,
    'ocho': 8,
    'nueve': 9,
    'diez': 10,
    'jun': 1,
    "ka'a": 2,
    'oox': 3,
    'kan': 4,
    "jo'": 5,
    'wak': 6,
    'uk': 7,
    'waxak': 8,
    'bolon': 9,
    'lajun': 10,
  };

  static const List<String> _ordenCategoriasPreferido = [
    'Animales',
    'Colores',
    'Números',
    'Partes_cuerpo',
    'Saludos',
  ];

  // ---------- Respaldo local (en caso de falta de conexión) ----------
  static const Map<String, Map<String, Map<String, String>>> _respaldoLocal = {
    'Animales': {
      'Ayiin': {
        'Audio': '',
        'Imagen':
            'https://firebasestorage.googleapis.com/v0/b/mayitas-9bde2.firebasestorage.app/o/Memorama%2FYucas%2FAyiin-SF.png?alt=media&token=753db76f-06a9-4a91-9a3d-219410b7932e',
        'Maya': 'Ayiin',
        'Pronunciación': '',
        'Traducción': 'Cocodrilo',
      },
      'Báalam': {
        'Audio': '',
        'Imagen':
            'https://firebasestorage.googleapis.com/v0/b/mayitas-9bde2.firebasestorage.app/o/Memorama%2FYucas%2FBaalam-SF.png?alt=media&token=671a1e67-81db-4e7c-b0e6-c500e0578d9d',
        'Maya': 'Báalam',
        'Pronunciación': '',
        'Traducción': 'Jaguar',
      },
      "Chak mo'ol": {
        'Audio': '',
        'Imagen':
            'https://firebasestorage.googleapis.com/v0/b/mayitas-9bde2.firebasestorage.app/o/Memorama%2FYucas%2FChak%20mool-SF.png?alt=media&token=c6d628f7-b85b-4a60-98b4-abebe0fc57ea',
        'Maya': "Chak mo'ol",
        'Pronunciación': '',
        'Traducción': 'Flamenco rosa',
      },
      'Kej': {
        'Audio': '',
        'Imagen':
            'https://firebasestorage.googleapis.com/v0/b/mayitas-9bde2.firebasestorage.app/o/Memorama%2FYucas%2FKej-SF.png?alt=media&token=651d963a-1b0c-47d5-8615-690b4bf61123',
        'Maya': 'Kej',
        'Pronunciación': '',
        'Traducción': 'Venado cola blanca',
      },
      "Ma'ax": {
        'Audio': '',
        'Imagen':
            'https://firebasestorage.googleapis.com/v0/b/mayitas-9bde2.firebasestorage.app/o/Memorama%2FYucas%2FMaax-SF.png?alt=media&token=59ec0cc8-e116-467a-a33a-3bd8b22586fb',
        'Maya': "Ma'ax",
        'Pronunciación': '',
        'Traducción': 'Mono araña',
      },
      'Toh': {
        'Audio': '',
        'Imagen':
            'https://firebasestorage.googleapis.com/v0/b/mayitas-9bde2.firebasestorage.app/o/Memorama%2FYucas%2FToh-SF.png?alt=media&token=82827d67-123f-40e6-8606-729b970c8262',
        'Maya': 'Toh',
        'Pronunciación': '',
        'Traducción': 'Pájaro toh',
      },
      'Tolok': {
        'Audio': '',
        'Imagen':
            'https://firebasestorage.googleapis.com/v0/b/mayitas-9bde2.firebasestorage.app/o/Memorama%2FYucas%2FTolok-SF.png?alt=media&token=bd3707fb-b833-4d97-afb2-74223b656796',
        'Maya': 'Tolok',
        'Pronunciación': '',
        'Traducción': 'Iguana',
      },
    },
    'Colores': {
      "Ch'ooch": {
        'Audio': '',
        'Imagen':
            'https://firebasestorage.googleapis.com/v0/b/mayitas-9bde2.firebasestorage.app/o/Ordenar_Colores%2FMancha_azul.webp?alt=media&token=8071d0fa-d133-4d30-93a1-2ec3423b1ce1',
        'Maya': "Ch'ooch",
        'Pronunciación': '',
        'Traducción': 'Azul',
      },
      'Chak': {
        'Audio': '',
        'Imagen':
            'https://firebasestorage.googleapis.com/v0/b/mayitas-9bde2.firebasestorage.app/o/Ordenar_Colores%2FMancha_rojo.webp?alt=media&token=b030f65c-adf5-4c95-9792-1c081d18685e',
        'Maya': 'Chak',
        'Pronunciación': '',
        'Traducción': 'Rojo',
      },
      "Chak k'an": {
        'Audio': '',
        'Imagen':
            'https://firebasestorage.googleapis.com/v0/b/mayitas-9bde2.firebasestorage.app/o/Ordenar_Colores%2FMancha_naranja.webp?alt=media&token=08a0bd3a-e7ba-495c-bed6-a5d524562435',
        'Maya': "Chak k'an",
        'Pronunciación': '',
        'Traducción': 'Naranja',
      },
      "K'an": {
        'Audio': '',
        'Imagen':
            'https://firebasestorage.googleapis.com/v0/b/mayitas-9bde2.firebasestorage.app/o/Ordenar_Colores%2FMancha_amarillo.webp?alt=media&token=707b84a4-c085-4f5e-871b-3bbf1d47b08c',
        'Maya': "K'an",
        'Pronunciación': '',
        'Traducción': 'Amarillo',
      },
      "Ya'ax": {
        'Audio': '',
        'Imagen':
            'https://firebasestorage.googleapis.com/v0/b/mayitas-9bde2.firebasestorage.app/o/Ordenar_Colores%2FMancha_verde.webp?alt=media&token=59d88583-df1a-403e-8a11-e8430e9cd7c4',
        'Maya': "Ya'ax",
        'Pronunciación': '',
        'Traducción': 'Verde',
      },
    },
    'Números': {
      'Jun': {
        'Audio': '',
        'Imagen':
            'https://firebasestorage.googleapis.com/v0/b/mayitas-9bde2.firebasestorage.app/o/numeros%2F1.webp?alt=media&token=23d62d8f-be35-4ad2-b168-f2fcaaf3d57f',
        'Maya': 'Jun',
        'Pronunciación': '',
        'Traducción': 'Uno',
      },
      "Ka'a": {
        'Audio': '',
        'Imagen':
            'https://firebasestorage.googleapis.com/v0/b/mayitas-9bde2.firebasestorage.app/o/numeros%2F2.webp?alt=media&token=a15b1c48-9fd6-476e-aafe-be7b5e9e3a60',
        'Maya': "Ka'a",
        'Pronunciación': '',
        'Traducción': 'Dos',
      },
      'Óox': {
        'Audio': '',
        'Imagen':
            'https://firebasestorage.googleapis.com/v0/b/mayitas-9bde2.firebasestorage.app/o/numeros%2F3.webp?alt=media&token=1e0b00f8-ad57-41e7-8f72-7b4fcff416fb',
        'Maya': 'Óox',
        'Pronunciación': '',
        'Traducción': 'Tres',
      },
      'Kan': {
        'Audio': '',
        'Imagen':
            'https://firebasestorage.googleapis.com/v0/b/mayitas-9bde2.firebasestorage.app/o/numeros%2F4.webp?alt=media&token=fefbc847-1897-4a6e-935d-d23ec0563072',
        'Maya': 'Kan',
        'Pronunciación': '',
        'Traducción': 'Cuatro',
      },
      "Jo'": {
        'Audio': '',
        'Imagen':
            'https://firebasestorage.googleapis.com/v0/b/mayitas-9bde2.firebasestorage.app/o/numeros%2F5.webp?alt=media&token=6eb9ca18-255f-4a4e-b825-db0db456ddae',
        'Maya': "Jo'",
        'Pronunciación': '',
        'Traducción': 'Cinco',
      },
      'Wak': {
        'Audio': '',
        'Imagen':
            'https://firebasestorage.googleapis.com/v0/b/mayitas-9bde2.firebasestorage.app/o/numeros%2F6.webp?alt=media&token=65ad5988-29c8-4619-9670-19a85c6f8374',
        'Maya': 'Wak',
        'Pronunciación': '',
        'Traducción': 'Seis',
      },
      'Uk': {
        'Audio': '',
        'Imagen':
            'https://firebasestorage.googleapis.com/v0/b/mayitas-9bde2.firebasestorage.app/o/numeros%2F7.webp?alt=media&token=5413f813-380a-48f8-8044-494e231a84e3',
        'Maya': 'Uk',
        'Pronunciación': '',
        'Traducción': 'Siete',
      },
      'Waxak': {
        'Audio': '',
        'Imagen':
            'https://firebasestorage.googleapis.com/v0/b/mayitas-9bde2.firebasestorage.app/o/numeros%2F8.webp?alt=media&token=02230546-a277-4833-83fb-c35894871d71',
        'Maya': 'Waxak',
        'Pronunciación': '',
        'Traducción': 'Ocho',
      },
      'Bolon': {
        'Audio': '',
        'Imagen':
            'https://firebasestorage.googleapis.com/v0/b/mayitas-9bde2.firebasestorage.app/o/numeros%2F9.webp?alt=media&token=7b3c79b6-fe0e-4596-a874-a8ed5cd728a0',
        'Maya': 'Bolon',
        'Pronunciación': '',
        'Traducción': 'Nueve',
      },
      'Lajun': {
        'Audio': '',
        'Imagen':
            'https://firebasestorage.googleapis.com/v0/b/mayitas-9bde2.firebasestorage.app/o/numeros%2F10.webp?alt=media&token=90239a1c-5b9c-4a47-a7fd-b798e0902d26',
        'Maya': 'Lajun',
        'Pronunciación': '',
        'Traducción': 'Diez',
      },
    },
    'Partes_cuerpo': {
      'Chi': {
        'Audio': '',
        'Imagen': '',
        'Maya': 'Chi',
        'Pronunciación': '',
        'Traducción': 'Boca',
      },
      'Ich': {
        'Audio': '',
        'Imagen': '',
        'Maya': 'Ich',
        'Pronunciación': '',
        'Traducción': 'Ojo',
      },
      "K'ab": {
        'Audio': '',
        'Imagen': '',
        'Maya': "K'ab",
        'Pronunciación': '',
        'Traducción': 'Mano',
      },
      'Nak': {
        'Audio': '',
        'Imagen': '',
        'Maya': 'Nak',
        'Pronunciación': '',
        'Traducción': 'Barriga',
      },
      'Ni': {
        'Audio': '',
        'Imagen': '',
        'Maya': 'Ni',
        'Pronunciación': '',
        'Traducción': 'Nariz',
      },
      'Ook': {
        'Audio': '',
        'Imagen': '',
        'Maya': 'Ook',
        'Pronunciación': '',
        'Traducción': 'Pie',
      },
      'Pool': {
        'Audio': '',
        'Imagen': '',
        'Maya': 'Pool',
        'Pronunciación': '',
        'Traducción': 'Cabeza',
      },
      'Xikin': {
        'Audio': '',
        'Imagen': '',
        'Maya': 'Xikin',
        'Pronunciación': '',
        'Traducción': 'Oreja',
      },
    },
  };

  // ---------- Estado ----------
  StreamSubscription<DatabaseEvent>? _subVocabulario;
  Timer? _timerRespaldo;

  final AudioPlayer _audioPlayer = AudioPlayer();
  StreamSubscription<void>? _subAudioFin;
  StreamSubscription<PlayerState>? _subAudioEstado;

  final TextEditingController _busquedaCtrl = TextEditingController();

  List<String> _categorias = [];
  List<PalabraDiccionario> _todasLasPalabras = [];
  String _categoriaSeleccionada = _todasClave;
  String _textoBusqueda = '';
  String? _palabraSeleccionadaId;

  bool _cargando = true;
  bool _usandoRespaldo = false;

  String? _audioCargandoId;
  String? _audioReproduciendoId;
  bool _pausoMusicaFondo = false;
  final ValueNotifier<int> _audioCambio = ValueNotifier<int>(0);

  @override
  void initState() {
    super.initState();
    SystemChrome.setPreferredOrientations([
      DeviceOrientation.landscapeLeft,
      DeviceOrientation.landscapeRight,
    ]);

    _configurarAudio();
    _escucharVocabulario();
  }

  @override
  void dispose() {
    _subVocabulario?.cancel();
    _timerRespaldo?.cancel();
    _subAudioFin?.cancel();
    _subAudioEstado?.cancel();
    _busquedaCtrl.dispose();
    _audioCambio.dispose();

    _audioPlayer.stop();
    _audioPlayer.dispose();
    _reanudarMusicaFondoSiAplica();

    SystemChrome.setPreferredOrientations([
      DeviceOrientation.landscapeLeft,
      DeviceOrientation.landscapeRight,
    ]);
    super.dispose();
  }

  // ---------- Firebase y parseo ----------

  void _escucharVocabulario() {
    // Si tarda demasiado sin respuesta (p. ej. sin internet), muestra el respaldo
    // mientras Firebase sigue escuchando en segundo plano.
    _timerRespaldo = Timer(const Duration(seconds: 4), () {
      if (!mounted || !_cargando) return;
      _aplicarMapaVocabulario(_respaldoLocal, esRespaldo: true);
    });

    final ref = FirebaseDatabase.instance.ref('Vocabulario');
    _subVocabulario = ref.onValue.listen(
      (event) {
        _timerRespaldo?.cancel();
        final raw = event.snapshot.value;
        if (raw is Map && raw.isNotEmpty) {
          _aplicarMapaVocabulario(raw, esRespaldo: false);
        } else {
          _aplicarMapaVocabulario(_respaldoLocal, esRespaldo: true);
        }
      },
      onError: (Object error) {
        debugPrint('PantallaDiccionario: error leyendo Vocabulario: $error');
        _timerRespaldo?.cancel();
        if (!mounted) return;
        if (_todasLasPalabras.isEmpty) {
          _aplicarMapaVocabulario(_respaldoLocal, esRespaldo: true);
        }
      },
    );
  }

  void _aplicarMapaVocabulario(
    Map<dynamic, dynamic> mapaRoot, {
    required bool esRespaldo,
  }) {
    final categoriasEncontradas = <String>[];
    final palabras = <PalabraDiccionario>[];

    mapaRoot.forEach((catKeyRaw, catValueRaw) {
      if (catValueRaw is! Map) return;
      final categoriaClave = catKeyRaw.toString().trim();
      if (categoriaClave.isEmpty) return;

      final categoriaNombre = _formatearCategoria(categoriaClave);
      final palabrasCategoria = <PalabraDiccionario>[];

      catValueRaw.forEach((wordKeyRaw, wordValueRaw) {
        if (wordValueRaw is! Map) return;
        final clave = wordKeyRaw.toString().trim();
        final maya = _leerCampo(wordValueRaw, ['Maya', 'maya'], fallback: clave);
        if (maya.isEmpty) return;

        final traduccion = _leerCampo(
          wordValueRaw,
          ['Traducción', 'Traduccion', 'traducción', 'traduccion'],
        );
        final pronunciacion = _leerCampo(
          wordValueRaw,
          ['Pronunciación', 'Pronunciacion', 'pronunciación', 'pronunciacion'],
        );
        final imagen = _leerCampo(
          wordValueRaw,
          ['Imagen', 'imagen', 'imagen_url'],
        );
        final audio = _leerCampo(
          wordValueRaw,
          ['Audio', 'audio', 'audio_url'],
        );

        palabrasCategoria.add(
          PalabraDiccionario(
            id: '$categoriaClave/$clave',
            clave: clave,
            categoriaClave: categoriaClave,
            categoriaNombre: categoriaNombre,
            maya: maya,
            traduccion: traduccion,
            pronunciacion: pronunciacion,
            imagen: imagen,
            audio: audio,
          ),
        );
      });

      if (palabrasCategoria.isNotEmpty) {
        _ordenarPalabrasDeCategoria(categoriaClave, palabrasCategoria);
        categoriasEncontradas.add(categoriaClave);
        palabras.addAll(palabrasCategoria);
      }
    });

    categoriasEncontradas.sort((a, b) {
      final ia = _ordenCategoriasPreferido.indexOf(a);
      final ib = _ordenCategoriasPreferido.indexOf(b);
      if (ia != -1 && ib != -1) return ia.compareTo(ib);
      if (ia != -1) return -1;
      if (ib != -1) return 1;
      return _normalizarTexto(a).compareTo(_normalizarTexto(b));
    });

    // Reordenamos la lista global siguiendo el orden de las categorías.
    final palabrasPorCat = <String, List<PalabraDiccionario>>{};
    for (final p in palabras) {
      palabrasPorCat.putIfAbsent(p.categoriaClave, () => []).add(p);
    }
    final listaFinal = <PalabraDiccionario>[];
    for (final cat in categoriasEncontradas) {
      listaFinal.addAll(palabrasPorCat[cat] ?? const []);
    }

    if (!mounted) return;
    setState(() {
      _categorias = categoriasEncontradas;
      _todasLasPalabras = listaFinal;
      _cargando = false;
      _usandoRespaldo = esRespaldo;

      if (_categoriaSeleccionada != _todasClave &&
          !_categorias.contains(_categoriaSeleccionada)) {
        _categoriaSeleccionada = _todasClave;
      }

      final filtradas = _palabrasFiltradas;
      if (filtradas.isEmpty) {
        _palabraSeleccionadaId = null;
      } else if (_palabraSeleccionadaId == null ||
          !filtradas.any((p) => p.id == _palabraSeleccionadaId)) {
        _palabraSeleccionadaId = filtradas.first.id;
      }
    });
  }

  void _ordenarPalabrasDeCategoria(
    String categoriaClave,
    List<PalabraDiccionario> lista,
  ) {
    final normCat = _normalizarTexto(categoriaClave);
    if (normCat.contains('numero')) {
      lista.sort((a, b) {
        final va = _ordenNumeros[_normalizarTexto(a.traduccion)] ??
            _ordenNumeros[_normalizarTexto(a.maya)] ??
            999;
        final vb = _ordenNumeros[_normalizarTexto(b.traduccion)] ??
            _ordenNumeros[_normalizarTexto(b.maya)] ??
            999;
        if (va != vb) return va.compareTo(vb);
        return _normalizarTexto(a.maya).compareTo(_normalizarTexto(b.maya));
      });
      return;
    }

    lista.sort(
      (a, b) => _normalizarTexto(a.maya).compareTo(_normalizarTexto(b.maya)),
    );
  }

  String _leerCampo(
    Map<dynamic, dynamic> mapa,
    List<String> claves, {
    String fallback = '',
  }) {
    for (final c in claves) {
      final valor = mapa[c];
      if (valor != null) {
        final texto = valor.toString().trim();
        if (texto.isNotEmpty) return texto;
      }
    }
    return fallback;
  }

  static String _formatearCategoria(String clave) {
    final norm = _normalizarTexto(clave);
    if (norm == 'partes_cuerpo' || norm == 'partes cuerpo') {
      return 'Partes del cuerpo';
    }
    if (norm == 'numeros') return 'Números';
    if (norm == 'saludos') return 'Saludos';

    final limpio = clave.replaceAll('_', ' ').trim();
    if (limpio.isEmpty) return 'General';
    return limpio[0].toUpperCase() + limpio.substring(1);
  }

  static String _normalizarTexto(String texto) {
    return texto
        .toLowerCase()
        .replaceAll('á', 'a')
        .replaceAll('é', 'e')
        .replaceAll('í', 'i')
        .replaceAll('ó', 'o')
        .replaceAll('ú', 'u')
        .replaceAll('ü', 'u')
        .replaceAll('ñ', 'n')
        .trim();
  }

  // ---------- Filtrado y selección ----------

  List<PalabraDiccionario> get _palabrasFiltradas {
    final q = _normalizarTexto(_textoBusqueda);
    return _todasLasPalabras.where((p) {
      if (_categoriaSeleccionada != _todasClave &&
          p.categoriaClave != _categoriaSeleccionada) {
        return false;
      }
      if (q.isEmpty) return true;
      return _normalizarTexto(p.maya).contains(q) ||
          _normalizarTexto(p.traduccion).contains(q) ||
          _normalizarTexto(p.pronunciacion).contains(q) ||
          _normalizarTexto(p.categoriaNombre).contains(q);
    }).toList();
  }

  PalabraDiccionario? get _palabraActiva {
    final lista = _palabrasFiltradas;
    if (lista.isEmpty) return null;
    if (_palabraSeleccionadaId != null) {
      for (final p in lista) {
        if (p.id == _palabraSeleccionadaId) return p;
      }
    }
    return lista.first;
  }

  int _conteoPorCategoria(String clave) {
    if (clave == _todasClave) return _todasLasPalabras.length;
    return _todasLasPalabras.where((p) => p.categoriaClave == clave).length;
  }

  void _seleccionarCategoria(String clave) {
    setState(() {
      _categoriaSeleccionada = clave;
      final lista = _palabrasFiltradas;
      _palabraSeleccionadaId = lista.isNotEmpty ? lista.first.id : null;
    });
  }

  void _navegarPalabra(int delta) {
    final lista = _palabrasFiltradas;
    if (lista.length <= 1) return;
    final actual = _palabraActiva;
    final idx = actual == null
        ? 0
        : lista.indexWhere((p) => p.id == actual.id).clamp(0, lista.length - 1);
    final siguiente = (idx + delta) % lista.length;
    setState(() {
      _palabraSeleccionadaId = lista[siguiente].id;
    });
  }

  // ---------- Audio de pronunciación ----------

  void _notificarCambioAudio() {
    _audioCambio.value++;
  }

  void _configurarAudio() {
    _audioPlayer.setReleaseMode(ReleaseMode.stop);

    _subAudioFin = _audioPlayer.onPlayerComplete.listen((_) {
      _reanudarMusicaFondoSiAplica();
      if (!mounted) return;
      setState(() {
        _audioReproduciendoId = null;
        _audioCargandoId = null;
      });
      _notificarCambioAudio();
    });

    _subAudioEstado = _audioPlayer.onPlayerStateChanged.listen((estado) {
      if (estado == PlayerState.stopped || estado == PlayerState.completed) {
        if (!mounted) return;
        if (_audioReproduciendoId != null || _audioCargandoId != null) {
          setState(() {
            _audioReproduciendoId = null;
            _audioCargandoId = null;
          });
          _notificarCambioAudio();
        }
      }
    });
  }

  void _reanudarMusicaFondoSiAplica() {
    if (_pausoMusicaFondo) {
      _pausoMusicaFondo = false;
      AudioService.instance.reanudarMusica();
    }
  }

  Future<void> _reproducirAudio(PalabraDiccionario palabra) async {
    final ruta = palabra.audio.trim();
    if (ruta.isEmpty) {
      _mostrarAviso('Audio de "${palabra.maya}" disponible próximamente.');
      return;
    }

    // Si ya se está reproduciendo esta misma palabra, la detenemos.
    if (_audioReproduciendoId == palabra.id) {
      await _audioPlayer.stop();
      _reanudarMusicaFondoSiAplica();
      if (!mounted) return;
      setState(() {
        _audioReproduciendoId = null;
        _audioCargandoId = null;
      });
      _notificarCambioAudio();
      return;
    }

    setState(() {
      _audioCargandoId = palabra.id;
      _audioReproduciendoId = null;
    });
    _notificarCambioAudio();

    try {
      await _audioPlayer.stop();

      // Pausa suavemente la música de fondo para que la voz se escuche clara.
      if (AudioService.instance.musicaSonando) {
        _pausoMusicaFondo = true;
        await AudioService.instance.pausarMusica();
      }

      final volumen = AudioService.instance.volumenEfectos > 0.1
          ? AudioService.instance.volumenEfectos
          : 1.0;

      Source source;
      if (ruta.startsWith('http://') || ruta.startsWith('https://')) {
        source = UrlSource(ruta);
      } else if (ruta.startsWith('gs://')) {
        final downloadUrl =
            await FirebaseStorage.instance.refFromURL(ruta).getDownloadURL();
        source = UrlSource(downloadUrl);
      } else {
        final assetPath =
            ruta.startsWith('assets/') ? ruta.substring(7) : ruta;
        source = AssetSource(assetPath);
      }

      await _audioPlayer.play(source, volume: volumen);
      if (!mounted) return;
      setState(() {
        _audioCargandoId = null;
        _audioReproduciendoId = palabra.id;
      });
      _notificarCambioAudio();
    } catch (e) {
      debugPrint('PantallaDiccionario: error reproduciendo audio "$ruta": $e');
      _reanudarMusicaFondoSiAplica();
      if (!mounted) return;
      setState(() {
        _audioCargandoId = null;
        _audioReproduciendoId = null;
      });
      _notificarCambioAudio();
      _mostrarAviso('No se pudo reproducir el audio de "${palabra.maya}".');
    }
  }

  void _mostrarAviso(String mensaje) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            mensaje,
            style: const TextStyle(
              color: _pergamino,
              fontWeight: FontWeight.bold,
            ),
          ),
          backgroundColor: _maderaOscura,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
            side: const BorderSide(color: _dorado, width: 1.5),
          ),
          duration: const Duration(seconds: 2),
        ),
      );
  }

  // ---------- Estilos visuales por categoría ----------

  _EstiloCategoria _estiloCategoria(String clave) {
    if (clave == _todasClave) {
      return const _EstiloCategoria(
        primario: _coral,
        secundario: _coralOscuro,
        fondoSuave: Color(0xFFFFEFE9),
        icono: Icons.menu_book_rounded,
      );
    }

    final norm = _normalizarTexto(clave);
    if (norm.contains('animal')) {
      return const _EstiloCategoria(
        primario: Color(0xFF4FB630),
        secundario: Color(0xFF337F1C),
        fondoSuave: Color(0xFFEAF8E3),
        icono: Icons.pets_rounded,
      );
    }
    if (norm.contains('color')) {
      return const _EstiloCategoria(
        primario: Color(0xFFE8A400),
        secundario: Color(0xFFB37600),
        fondoSuave: Color(0xFFFFF6D6),
        icono: Icons.palette_rounded,
      );
    }
    if (norm.contains('numero')) {
      return const _EstiloCategoria(
        primario: Color(0xFF2896E8),
        secundario: Color(0xFF1769A8),
        fondoSuave: Color(0xFFE4F4FF),
        icono: Icons.pin_rounded,
      );
    }
    if (norm.contains('cuerpo')) {
      return const _EstiloCategoria(
        primario: Color(0xFF00A395),
        secundario: Color(0xFF007368),
        fondoSuave: Color(0xFFE0F7F4),
        icono: Icons.accessibility_new_rounded,
      );
    }
    if (norm.contains('saludo')) {
      return const _EstiloCategoria(
        primario: Color(0xFF8E5CD6),
        secundario: Color(0xFF633A9E),
        fondoSuave: Color(0xFFF1E8FC),
        icono: Icons.forum_rounded,
      );
    }

    // Paleta determinística para categorías futuras agregadas en Firebase.
    const extras = [
      _EstiloCategoria(
        primario: Color(0xFFD9653B),
        secundario: Color(0xFFA2421F),
        fondoSuave: Color(0xFFFDECE5),
        icono: Icons.auto_stories_rounded,
      ),
      _EstiloCategoria(
        primario: Color(0xFF3E8E7E),
        secundario: Color(0xFF286357),
        fondoSuave: Color(0xFFE4F4F0),
        icono: Icons.spa_rounded,
      ),
      _EstiloCategoria(
        primario: Color(0xFFC75B7A),
        secundario: Color(0xFF8F3852),
        fondoSuave: Color(0xFFFBE9EE),
        icono: Icons.star_rounded,
      ),
    ];
    return extras[clave.hashCode.abs() % extras.length];
  }

  IconData _iconoRespaldoPalabra(PalabraDiccionario palabra) {
    final trad = _normalizarTexto(palabra.traduccion);
    switch (trad) {
      case 'ojo':
        return Icons.visibility_rounded;
      case 'oreja':
        return Icons.hearing_rounded;
      case 'mano':
        return Icons.back_hand_rounded;
      case 'boca':
        return Icons.sentiment_satisfied_alt_rounded;
      case 'cabeza':
        return Icons.face_rounded;
      case 'pie':
        return Icons.directions_walk_rounded;
      case 'nariz':
        return Icons.air_rounded;
      case 'barriga':
        return Icons.accessibility_new_rounded;
      default:
        return _estiloCategoria(palabra.categoriaClave).icono;
    }
  }

  // ---------- Widgets de interfaz ----------

  Widget _encabezado(double alto, int totalMostradas) {
    return Container(
      height: alto,
      padding: EdgeInsets.symmetric(horizontal: alto * 0.16),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFFE0BE86), Color(0xFFC9A56F), Color(0xFFB0874B)],
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
        ),
        borderRadius: BorderRadius.circular(alto * 0.28),
        border: Border.all(color: _maderaBorde, width: 2.5),
        boxShadow: const [
          BoxShadow(color: Colors.black38, blurRadius: 8, offset: Offset(0, 3)),
        ],
      ),
      child: Row(
        children: [
          // Botón regresar
          InkWell(
            onTap: () => Navigator.of(context).maybePop(),
            customBorder: const CircleBorder(),
            child: Container(
              width: alto * 0.72,
              height: alto * 0.72,
              decoration: BoxDecoration(
                color: _maderaOscura,
                shape: BoxShape.circle,
                border: Border.all(color: _dorado, width: 1.5),
              ),
              child: Icon(
                Icons.arrow_back_rounded,
                color: const Color(0xFFFFE3A2),
                size: alto * 0.42,
              ),
            ),
          ),
          SizedBox(width: alto * 0.2),

          // Título del módulo
          Container(
            padding: EdgeInsets.symmetric(
              horizontal: alto * 0.30,
              vertical: alto * 0.10,
            ),
            decoration: BoxDecoration(
              color: _maderaOscura,
              borderRadius: BorderRadius.circular(alto * 0.24),
              border: Border.all(color: _dorado, width: 1.5),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.menu_book_rounded,
                  color: _dorado,
                  size: alto * 0.36,
                ),
                SizedBox(width: alto * 0.12),
                Text(
                  'Diccionario Maya',
                  style: TextStyle(
                    fontSize: alto * 0.32,
                    fontWeight: FontWeight.bold,
                    color: const Color(0xFFFFE3A2),
                  ),
                ),
              ],
            ),
          ),
          SizedBox(width: alto * 0.22),

          // Buscador en vivo
          Expanded(
            child: Container(
              height: alto * 0.68,
              decoration: BoxDecoration(
                color: _pergaminoClaro,
                borderRadius: BorderRadius.circular(alto * 0.34),
                border: Border.all(color: _maderaBorde, width: 1.5),
              ),
              child: TextField(
                controller: _busquedaCtrl,
                onChanged: (valor) {
                  setState(() {
                    _textoBusqueda = valor;
                    final lista = _palabrasFiltradas;
                    if (lista.isEmpty) {
                      _palabraSeleccionadaId = null;
                    } else if (_palabraSeleccionadaId == null ||
                        !lista.any((p) => p.id == _palabraSeleccionadaId)) {
                      _palabraSeleccionadaId = lista.first.id;
                    }
                  });
                },
                style: TextStyle(
                  color: _textoOscuro,
                  fontSize: alto * 0.27,
                  fontWeight: FontWeight.w600,
                ),
                cursorColor: _maderaBorde,
                textAlignVertical: TextAlignVertical.center,
                decoration: InputDecoration(
                  isDense: true,
                  hintText: 'Buscar palabra en maya o español...',
                  hintStyle: TextStyle(
                    color: _textoSecundario.withValues(alpha: 0.7),
                    fontSize: alto * 0.25,
                  ),
                  prefixIcon: Icon(
                    Icons.search_rounded,
                    color: _maderaBorde,
                    size: alto * 0.36,
                  ),
                  suffixIcon: _textoBusqueda.isEmpty
                      ? null
                      : IconButton(
                          padding: EdgeInsets.zero,
                          icon: Icon(
                            Icons.close_rounded,
                            color: _maderaBorde,
                            size: alto * 0.34,
                          ),
                          onPressed: () {
                            _busquedaCtrl.clear();
                            setState(() {
                              _textoBusqueda = '';
                              final lista = _palabrasFiltradas;
                              _palabraSeleccionadaId =
                                  lista.isNotEmpty ? lista.first.id : null;
                            });
                          },
                        ),
                  border: InputBorder.none,
                  contentPadding: EdgeInsets.symmetric(
                    vertical: alto * 0.14,
                    horizontal: 4,
                  ),
                ),
              ),
            ),
          ),
          SizedBox(width: alto * 0.18),

          // Contador de palabras
          Container(
            padding: EdgeInsets.symmetric(
              horizontal: alto * 0.24,
              vertical: alto * 0.11,
            ),
            decoration: BoxDecoration(
              color: _coralOscuro,
              borderRadius: BorderRadius.circular(alto * 0.24),
              border: Border.all(color: const Color(0xFFFFD9CE), width: 1.4),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (_usandoRespaldo) ...[
                  Icon(
                    Icons.cloud_off_rounded,
                    color: const Color(0xFFFFE3A2),
                    size: alto * 0.28,
                  ),
                  SizedBox(width: alto * 0.08),
                ],
                Text(
                  '$totalMostradas ${_todasLasPalabras.length == totalMostradas ? 'palabras' : '/ ${_todasLasPalabras.length}'}',
                  style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                    fontSize: alto * 0.25,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _barraCategorias(double altoBarra) {
    final items = <String>[_todasClave, ..._categorias];

    return SizedBox(
      height: altoBarra,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: items.length,
        separatorBuilder: (_, _) => const SizedBox(width: 8),
        itemBuilder: (context, index) {
          final clave = items[index];
          final activa = _categoriaSeleccionada == clave;
          final estilo = _estiloCategoria(clave);
          final titulo =
              clave == _todasClave ? 'Todas' : _formatearCategoria(clave);
          final cantidad = _conteoPorCategoria(clave);

          return GestureDetector(
            onTap: () => _seleccionarCategoria(clave),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              decoration: BoxDecoration(
                color: activa ? estilo.primario : _pergamino,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: activa ? Colors.white : _pergaminoBorde,
                  width: activa ? 2 : 1.5,
                ),
                boxShadow: [
                  BoxShadow(
                    color: activa
                        ? estilo.secundario.withValues(alpha: 0.45)
                        : Colors.black26,
                    blurRadius: activa ? 6 : 3,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    estilo.icono,
                    size: 16,
                    color: activa ? Colors.white : estilo.primario,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    titulo,
                    style: TextStyle(
                      color: activa ? Colors.white : _textoOscuro,
                      fontWeight: FontWeight.bold,
                      fontSize: 13.5,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                    decoration: BoxDecoration(
                      color: activa
                          ? Colors.black.withValues(alpha: 0.20)
                          : estilo.primario.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      '$cantidad',
                      style: TextStyle(
                        color: activa ? Colors.white : estilo.secundario,
                        fontWeight: FontWeight.bold,
                        fontSize: 11.5,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  /// Escenario diseñado especialmente para imágenes sin fondo (PNG/WebP):
  /// usa fondo radial claro y `BoxFit.contain` para que ninguna silueta
  /// transparente se recorte o se pierda contra el fondo.
  Widget _escenarioImagenSinFondo(
    PalabraDiccionario palabra, {
    required _EstiloCategoria estilo,
    double padding = 3,
    double radio = 13,
  }) {
    final fallback = Center(
      child: Container(
        padding: const EdgeInsets.all(11),
        decoration: BoxDecoration(
          color: estilo.primario.withValues(alpha: 0.15),
          shape: BoxShape.circle,
          border: Border.all(
            color: estilo.primario.withValues(alpha: 0.35),
            width: 1.5,
          ),
        ),
        child: Icon(
          _iconoRespaldoPalabra(palabra),
          color: estilo.secundario,
          size: 28,
        ),
      ),
    );

    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        gradient: RadialGradient(
          colors: [
            Colors.white,
            estilo.fondoSuave,
          ],
          radius: 0.85,
        ),
        borderRadius: BorderRadius.circular(radio),
        border: Border.all(
          color: estilo.primario.withValues(alpha: 0.28),
          width: 1.2,
        ),
      ),
      child: Padding(
        padding: EdgeInsets.all(padding),
        child: !palabra.tieneImagen
            ? fallback
            : CachedNetworkImage(
                imageUrl: palabra.imagen,
                fit: BoxFit.contain,
                fadeInDuration: const Duration(milliseconds: 180),
                placeholder: (_, _) => Center(
                  child: SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.2,
                      color: estilo.primario,
                    ),
                  ),
                ),
                errorWidget: (_, _, _) => fallback,
              ),
      ),
    );
  }

  Widget _botonAudioCompacto(
    PalabraDiccionario palabra,
    _EstiloCategoria estilo,
  ) {
    final cargando = _audioCargandoId == palabra.id;
    final sonando = _audioReproduciendoId == palabra.id;
    final disponible = palabra.tieneAudio;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () => _reproducirAudio(palabra),
        customBorder: const CircleBorder(),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          width: 28,
          height: 28,
          decoration: BoxDecoration(
            color: sonando
                ? estilo.primario
                : disponible
                    ? estilo.primario.withValues(alpha: 0.16)
                    : _pergaminoBorde.withValues(alpha: 0.22),
            shape: BoxShape.circle,
            border: Border.all(
              color: sonando
                  ? Colors.white
                  : disponible
                      ? estilo.primario
                      : _pergaminoBorde.withValues(alpha: 0.55),
              width: 1.2,
            ),
          ),
          child: cargando
              ? Padding(
                  padding: const EdgeInsets.all(6),
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: estilo.secundario,
                  ),
                )
              : Icon(
                  sonando
                      ? Icons.stop_rounded
                      : disponible
                          ? Icons.volume_up_rounded
                          : Icons.volume_off_rounded,
                  size: 16,
                  color: sonando
                      ? Colors.white
                      : disponible
                          ? estilo.secundario
                          : _textoSecundario.withValues(alpha: 0.55),
                ),
        ),
      ),
    );
  }

  bool _esCategoriaSaludos(String categoriaClave) =>
      _normalizarTexto(categoriaClave).contains('saludo');

  Widget _tarjetaPalabra(
    PalabraDiccionario palabra, {
    required bool seleccionada,
    required bool abrirModalAlTocar,
  }) {
    final estilo = _estiloCategoria(palabra.categoriaClave);
    final esSaludos = _esCategoriaSaludos(palabra.categoriaClave);
    final textoTraduccion = palabra.traduccion.isNotEmpty
        ? palabra.traduccion
        : 'Sin traducción';
    final estiloTraduccion = TextStyle(
      color: estilo.secundario,
      fontWeight: FontWeight.bold,
      fontSize: 15.5,
      height: 1.05,
    );

    return GestureDetector(
      onTap: () {
        setState(() => _palabraSeleccionadaId = palabra.id);
        if (abrirModalAlTocar) {
          _abrirDialogoDetalle(palabra);
        }
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.all(5),
        decoration: BoxDecoration(
          color: seleccionada ? _pergaminoClaro : _pergamino,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: seleccionada ? estilo.primario : _pergaminoBorde,
            width: seleccionada ? 2.6 : 1.5,
          ),
          boxShadow: [
            BoxShadow(
              color: seleccionada
                  ? estilo.primario.withValues(alpha: 0.35)
                  : Colors.black26,
              blurRadius: seleccionada ? 8 : 4,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Escenario de imagen sin fondo + etiqueta de categoría y audio rápido
            Expanded(
              child: Stack(
                children: [
                  _escenarioImagenSinFondo(
                    palabra,
                    estilo: estilo,
                    padding: 2,
                    radio: 13,
                  ),
                  Positioned(
                    top: 4,
                    left: 4,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: estilo.primario.withValues(alpha: 0.90),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Icon(
                        estilo.icono,
                        color: Colors.white,
                        size: 11,
                      ),
                    ),
                  ),
                  Positioned(
                    top: 3,
                    right: 3,
                    child: _botonAudioCompacto(palabra, estilo),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 5),

            // Solo traducción en español con el color de su categoría.
            // En la categoría Saludos, las frases largas se desplazan suavemente.
            esSaludos
                ? _TextoDesplazable(
                    key: ValueKey('card_${palabra.id}_$textoTraduccion'),
                    texto: textoTraduccion,
                    style: estiloTraduccion,
                    centrarSiCabe: true,
                  )
                : Text(
                    textoTraduccion,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    style: estiloTraduccion,
                  ),
          ],
        ),
      ),
    );
  }

  /// Panel lateral de detalle ("Ficha de la palabra") sin imagen ni español:
  /// muestra categoría, palabra en maya, campo de pronunciación y botón de audio.
  Widget _panelDetalle(
    PalabraDiccionario palabra, {
    required int indiceActual,
    required int totalFiltradas,
    bool esDialogo = false,
  }) {
    final estilo = _estiloCategoria(palabra.categoriaClave);
    final esSaludos = _esCategoriaSaludos(palabra.categoriaClave);
    final cargandoAudio = _audioCargandoId == palabra.id;
    final sonandoAudio = _audioReproduciendoId == palabra.id;
    final tieneAudio = palabra.tieneAudio;

    return Container(
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: _pergamino,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: _maderaBorde, width: 2.5),
        boxShadow: const [
          BoxShadow(color: Colors.black38, blurRadius: 10, offset: Offset(0, 4)),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Fila superior: Categoría + navegación Anterior/Siguiente
          Row(
            children: [
              Flexible(
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: estilo.primario,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(estilo.icono, color: Colors.white, size: 14),
                      const SizedBox(width: 5),
                      Flexible(
                        child: Text(
                          palabra.categoriaNombre,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                            fontSize: 12,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const Spacer(),
              if (!esDialogo && totalFiltradas > 1) ...[
                Text(
                  '${indiceActual + 1}/$totalFiltradas',
                  style: const TextStyle(
                    color: _textoSecundario,
                    fontWeight: FontWeight.bold,
                    fontSize: 12,
                  ),
                ),
                const SizedBox(width: 6),
                _botonFlecha(
                  Icons.chevron_left_rounded,
                  () => _navegarPalabra(-1),
                ),
                const SizedBox(width: 4),
                _botonFlecha(
                  Icons.chevron_right_rounded,
                  () => _navegarPalabra(1),
                ),
              ],
              if (esDialogo)
                _botonFlecha(
                  Icons.close_rounded,
                  () => Navigator.of(context).pop(),
                ),
            ],
          ),
          const SizedBox(height: 6),

          // Palabra en Maya y campo Pronunciación (sin español)
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  flex: 5,
                  child: _chipAtributo(
                    etiqueta: 'En Maya',
                    valor: palabra.maya,
                    icono: Icons.auto_awesome_rounded,
                    colorAcento: estilo.primario,
                    destacado: true,
                    fondoEspecial: estilo.fondoSuave,
                    desplazarTexto: esSaludos,
                  ),
                ),
                const SizedBox(height: 8),
                Expanded(
                  flex: 5,
                  child: _chipAtributo(
                    etiqueta: 'Pronunciación',
                    valor: palabra.tienePronunciacion
                        ? palabra.pronunciacion
                        : '—',
                    icono: Icons.record_voice_over_rounded,
                    colorAcento: palabra.tienePronunciacion
                        ? estilo.secundario
                        : _textoSecundario.withValues(alpha: 0.7),
                    esTenue: !palabra.tienePronunciacion,
                    desplazarTexto: esSaludos && palabra.tienePronunciacion,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 6),

          // Botón de audio principal
          SizedBox(
            height: 36,
            child: ElevatedButton.icon(
              onPressed: () => _reproducirAudio(palabra),
              style: ElevatedButton.styleFrom(
                backgroundColor: sonandoAudio
                    ? _coralOscuro
                    : tieneAudio
                        ? estilo.primario
                        : const Color(0xFFD9C7A7),
                foregroundColor:
                    tieneAudio || sonandoAudio ? Colors.white : _textoSecundario,
                elevation: tieneAudio ? 3 : 0,
                padding: const EdgeInsets.symmetric(horizontal: 12),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                  side: BorderSide(
                    color: sonandoAudio
                        ? _dorado
                        : tieneAudio
                            ? estilo.secundario
                            : _pergaminoBorde,
                    width: 1.4,
                  ),
                ),
              ),
              icon: cargandoAudio
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : Icon(
                      sonandoAudio
                          ? Icons.stop_circle_rounded
                          : tieneAudio
                              ? Icons.volume_up_rounded
                              : Icons.volume_off_rounded,
                      size: 19,
                    ),
              label: Text(
                cargandoAudio
                    ? 'Cargando audio...'
                    : sonandoAudio
                        ? 'Detener audio'
                        : tieneAudio
                            ? 'Escuchar pronunciación'
                            : 'Audio próximamente',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 13.5,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _chipAtributo({
    required String etiqueta,
    required String valor,
    required IconData icono,
    required Color colorAcento,
    bool esTenue = false,
    bool destacado = false,
    Color? fondoEspecial,
    bool desplazarTexto = false,
  }) {
    final estiloValor = TextStyle(
      color: esTenue ? _textoSecundario.withValues(alpha: 0.65) : _textoOscuro,
      fontSize: desplazarTexto
          ? (destacado ? 22 : 18)
          : (destacado ? 34 : 26),
      height: 1.05,
      fontWeight: FontWeight.bold,
      fontStyle: esTenue ? FontStyle.italic : FontStyle.normal,
    );

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
      decoration: BoxDecoration(
        color: fondoEspecial ?? _pergaminoClaro,
        borderRadius: BorderRadius.circular(13),
        border: Border.all(
          color: destacado
              ? colorAcento.withValues(alpha: 0.65)
              : _pergaminoBorde.withValues(alpha: 0.7),
          width: destacado ? 1.8 : 1.2,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(icono, size: 10, color: colorAcento),
              const SizedBox(width: 4),
              Expanded(
                child: Text(
                  etiqueta,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: destacado
                        ? colorAcento
                        : _textoSecundario.withValues(alpha: 0.78),
                    fontSize: 9.5,
                    height: 1.0,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 1),
          Expanded(
            child: Align(
              alignment: Alignment.centerLeft,
              child: desplazarTexto
                  ? _TextoDesplazable(
                      key: ValueKey('chip_${etiqueta}_$valor'),
                      texto: valor,
                      style: estiloValor,
                    )
                  : FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        valor,
                        maxLines: 1,
                        style: estiloValor,
                      ),
                    ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _botonFlecha(IconData icono, VoidCallback onTap) {
    return InkWell(
      onTap: onTap,
      customBorder: const CircleBorder(),
      child: Container(
        width: 26,
        height: 26,
        decoration: BoxDecoration(
          color: _maderaOscura,
          shape: BoxShape.circle,
          border: Border.all(color: _dorado, width: 1.2),
        ),
        child: Icon(icono, color: _dorado, size: 18),
      ),
    );
  }

  void _abrirDialogoDetalle(PalabraDiccionario palabra) {
    showDialog<void>(
      context: context,
      builder: (_) => Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: const EdgeInsets.all(20),
        child: SizedBox(
          width: 330,
          height: 290,
          child: ValueListenableBuilder<int>(
            valueListenable: _audioCambio,
            builder: (_, _, _) => _panelDetalle(
              palabra,
              indiceActual: 0,
              totalFiltradas: 1,
              esDialogo: true,
            ),
          ),
        ),
      ),
    );
  }

  Widget _estadoVacio() {
    return Center(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 18),
        decoration: BoxDecoration(
          color: _pergamino,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: _maderaBorde, width: 2),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.search_off_rounded,
              color: _maderaBorde,
              size: 40,
            ),
            const SizedBox(height: 8),
            const Text(
              'No encontramos palabras con ese filtro',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: _textoOscuro,
                fontWeight: FontWeight.bold,
                fontSize: 16,
              ),
            ),
            const SizedBox(height: 6),
            TextButton.icon(
              onPressed: () {
                _busquedaCtrl.clear();
                setState(() {
                  _textoBusqueda = '';
                  _categoriaSeleccionada = _todasClave;
                  final lista = _palabrasFiltradas;
                  _palabraSeleccionadaId =
                      lista.isNotEmpty ? lista.first.id : null;
                });
              },
              icon: const Icon(Icons.refresh_rounded, color: _coralOscuro),
              label: const Text(
                'Ver todas las palabras',
                style: TextStyle(
                  color: _coralOscuro,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ---------- BUILD ----------

  @override
  Widget build(BuildContext context) {
    final filtradas = _palabrasFiltradas;
    final activa = _palabraActiva;
    final indiceActiva = activa == null
        ? 0
        : filtradas.indexWhere((p) => p.id == activa.id).clamp(0, filtradas.length - 1);

    return Scaffold(
      backgroundColor: const Color(0xFF29452A),
      resizeToAvoidBottomInset: false,
      body: Stack(
        fit: StackFit.expand,
        children: [
          // Fondo Mayitas
          Image.asset(_imagenFondo, fit: BoxFit.cover),
          Container(color: Colors.black.withValues(alpha: 0.22)),

          // Borde maya inferior
          const Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            height: 22,
            child: DecoratedBox(
              decoration: BoxDecoration(
                image: DecorationImage(
                  image: AssetImage(_imagenBorde),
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
                final altoEncabezado = (h * 0.14).clamp(44.0, 58.0);
                final altoCategorias = (h * 0.105).clamp(34.0, 42.0);
                final esPantallaAncha = w >= 620;
                final columnasGrid = esPantallaAncha
                    ? (w >= 1060 ? 4 : 3)
                    : (w >= 420 ? 3 : 2);

                return Padding(
                  padding: EdgeInsets.fromLTRB(
                    w * 0.022,
                    h * 0.02,
                    w * 0.022,
                    24,
                  ),
                  child: Column(
                    children: [
                      _encabezado(altoEncabezado, filtradas.length),
                      SizedBox(height: h * 0.018),
                      _barraCategorias(altoCategorias),
                      SizedBox(height: h * 0.018),
                      Expanded(
                        child: _cargando
                            ? const Center(
                                child: CircularProgressIndicator(
                                  color: _dorado,
                                ),
                              )
                            : filtradas.isEmpty
                                ? _estadoVacio()
                                : esPantallaAncha
                                    ? Row(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.stretch,
                                        children: [
                                          // Cuadrícula de palabras
                                          Expanded(
                                            flex: 66,
                                            child: GridView.builder(
                                              padding: const EdgeInsets.only(
                                                right: 6,
                                                bottom: 4,
                                              ),
                                              gridDelegate:
                                                  SliverGridDelegateWithFixedCrossAxisCount(
                                                crossAxisCount: columnasGrid,
                                                mainAxisSpacing: 8,
                                                crossAxisSpacing: 8,
                                                childAspectRatio: 0.92,
                                              ),
                                              itemCount: filtradas.length,
                                              itemBuilder: (context, index) {
                                                final p = filtradas[index];
                                                return _tarjetaPalabra(
                                                  p,
                                                  seleccionada:
                                                      activa?.id == p.id,
                                                  abrirModalAlTocar: false,
                                                );
                                              },
                                            ),
                                          ),
                                          const SizedBox(width: 10),

                                          // Ficha destacada de la palabra seleccionada
                                          Expanded(
                                            flex: 34,
                                            child: activa == null
                                                ? const SizedBox.shrink()
                                                : _panelDetalle(
                                                    activa,
                                                    indiceActual: indiceActiva,
                                                    totalFiltradas:
                                                        filtradas.length,
                                                  ),
                                          ),
                                        ],
                                      )
                                    : GridView.builder(
                                        padding:
                                            const EdgeInsets.only(bottom: 4),
                                        gridDelegate:
                                            SliverGridDelegateWithFixedCrossAxisCount(
                                          crossAxisCount: columnasGrid,
                                          mainAxisSpacing: 8,
                                          crossAxisSpacing: 8,
                                          childAspectRatio: 0.92,
                                        ),
                                        itemCount: filtradas.length,
                                        itemBuilder: (context, index) {
                                          final p = filtradas[index];
                                          return _tarjetaPalabra(
                                            p,
                                            seleccionada: activa?.id == p.id,
                                            abrirModalAlTocar: true,
                                          );
                                        },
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
}

/// Texto de una sola línea que se desplaza suavemente desde el primer carácter
/// hasta el último cuando no cabe en el ancho disponible (usado en Saludos).
class _TextoDesplazable extends StatefulWidget {
  final String texto;
  final TextStyle style;
  final bool centrarSiCabe;

  const _TextoDesplazable({
    super.key,
    required this.texto,
    required this.style,
    this.centrarSiCabe = false,
  });

  @override
  State<_TextoDesplazable> createState() => _TextoDesplazableState();
}

class _TextoDesplazableState extends State<_TextoDesplazable> {
  final ScrollController _scrollCtrl = ScrollController();
  bool _corriendo = false;
  int _cicloId = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _iniciarCiclo());
  }

  @override
  void didUpdateWidget(covariant _TextoDesplazable oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.texto != widget.texto || oldWidget.style != widget.style) {
      _cicloId++;
      _corriendo = false;
      if (_scrollCtrl.hasClients) {
        _scrollCtrl.jumpTo(0);
      }
      WidgetsBinding.instance.addPostFrameCallback((_) => _iniciarCiclo());
    }
  }

  @override
  void dispose() {
    _cicloId++;
    _scrollCtrl.dispose();
    super.dispose();
  }

  Future<void> _iniciarCiclo() async {
    if (_corriendo || !mounted) return;
    _corriendo = true;
    final miCiclo = ++_cicloId;

    while (mounted && miCiclo == _cicloId) {
      await Future<void>.delayed(const Duration(milliseconds: 1100));
      if (!mounted || miCiclo != _cicloId) break;
      if (!_scrollCtrl.hasClients) break;

      final maxScroll = _scrollCtrl.position.maxScrollExtent;
      if (maxScroll <= 1.0) {
        _corriendo = false;
        return;
      }

      final ms = (maxScroll / 38.0 * 1000).round().clamp(1200, 9000);
      await _scrollCtrl.animateTo(
        maxScroll,
        duration: Duration(milliseconds: ms),
        curve: Curves.linear,
      );
      if (!mounted || miCiclo != _cicloId) break;

      await Future<void>.delayed(const Duration(milliseconds: 1100));
      if (!mounted || miCiclo != _cicloId) break;
      if (_scrollCtrl.hasClients) {
        _scrollCtrl.jumpTo(0);
      }
    }

    _corriendo = false;
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final painter = TextPainter(
          text: TextSpan(text: widget.texto, style: widget.style),
          maxLines: 1,
          textDirection: TextDirection.ltr,
        )..layout();

        final cabe = painter.width <= constraints.maxWidth;
        if (cabe) {
          return SizedBox(
            width: constraints.maxWidth,
            child: Text(
              widget.texto,
              maxLines: 1,
              textAlign:
                  widget.centrarSiCabe ? TextAlign.center : TextAlign.left,
              style: widget.style,
            ),
          );
        }

        if (!_corriendo) {
          WidgetsBinding.instance.addPostFrameCallback((_) => _iniciarCiclo());
        }

        return SingleChildScrollView(
          controller: _scrollCtrl,
          scrollDirection: Axis.horizontal,
          physics: const NeverScrollableScrollPhysics(),
          child: Padding(
            padding: const EdgeInsets.only(right: 8),
            child: Text(
              widget.texto,
              maxLines: 1,
              softWrap: false,
              style: widget.style,
            ),
          ),
        );
      },
    );
  }
}
