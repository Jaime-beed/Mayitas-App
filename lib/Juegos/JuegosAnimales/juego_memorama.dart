import 'dart:async';
import 'dart:math';

import 'package:Mayitas/Services/audio_service.dart';
import 'package:Mayitas/Services/progreso_service.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../instrucciones_juego.dart';

// =====================================================
// JUEGO: MEMORAMA MAYA (animales)
// Los animales (imagen, palabra en maya, traducción y audio)
// se cargan desde Firebase (Vocabulario/Animales), con respaldo local.
// =====================================================

/// Un par de cartas del memorama.
/// Cada [ParMemorama] genera DOS cartas idénticas en el tablero.
class ParMemorama {
  final String id;
  final String maya;
  final String traduccion;
  final String imagen;
  final String pronunciacion;
  final String audio;

  const ParMemorama({
    required this.id,
    required this.maya,
    required this.traduccion,
    required this.imagen,
    this.pronunciacion = '',
    this.audio = '',
  });
}

/// Carta individual del tablero
class _Carta {
  ParMemorama par;
  bool volteada = false;
  bool encontrada = false;

  _Carta(this.par);
}

class JuegoMemorama extends StatefulWidget {
  const JuegoMemorama({super.key});

  @override
  State<JuegoMemorama> createState() => _JuegoMemoramaState();
}

class _JuegoMemoramaState extends State<JuegoMemorama> {
  // ---------- Configuración ----------

  static const String imagenFondo = 'assets/Fondos/FondoJuego.png';
  static const String imagenBorde = 'assets/Fondos/borde.png';

  // Imagen de la parte trasera de las cartas.
  static const String imagenReverso =
      'assets/animales/Tarjeta Detras Cuadrado.jpg';

  // Música propia del juego (cuando tengas la canción, guárdala como
  // assets/music/memorama.mp3 y declárala en pubspec.yaml).
  static const String musicaJuego = 'music/memorama.mp3';

  // Tamaño del tablero. filas x columnas debe dar un número PAR.
  // Ejemplos: 2 x 5 = 10 cartas (5 pares), 3 x 6 = 18 cartas (9 pares).

  static const int filas = 2;
  static const int columnas = 5;

  // Tamaño de las cartas respecto al máximo que cabe en pantalla.
  static const double factorTamano = 0.90;

  static const BoxFit ajusteImagen = BoxFit.contain;

  // Zoom de la imagen dentro de su carta
  static const double zoomImagen = 1.0;

  // Franja decorativa (borde.png) en la parte de abajo de la pantalla.
  static const bool mostrarBordeInferior = false;

  static const int puntajeMaximo = 100;

  // =====================================================
  // RESPALDO DE ANIMALES (se reemplaza en vivo con Vocabulario/Animales)
  // =====================================================
  static const List<ParMemorama> _bancoRespaldo = [
    ParMemorama(
      id: 'Ayiin',
      maya: 'Ayiin',
      traduccion: 'Cocodrilo',
      imagen:
          'https://firebasestorage.googleapis.com/v0/b/mayitas-9bde2.firebasestorage.app/o/Memorama%2FYucas%2FAyiin-SF.png?alt=media&token=753db76f-06a9-4a91-9a3d-219410b7932e',
    ),
    ParMemorama(
      id: 'Báalam',
      maya: 'Báalam',
      traduccion: 'Jaguar',
      imagen:
          'https://firebasestorage.googleapis.com/v0/b/mayitas-9bde2.firebasestorage.app/o/Memorama%2FYucas%2FBaalam-SF.png?alt=media&token=671a1e67-81db-4e7c-b0e6-c500e0578d9d',
    ),
    ParMemorama(
      id: "Ch'ich'",
      maya: "Ch'ich'",
      traduccion: 'Periquito',
      imagen:
          "https://firebasestorage.googleapis.com/v0/b/mayitas-9bde2.firebasestorage.app/o/Memorama%2FDomesticos%2FCh'ich'-SF.png?alt=media&token=6e0b5fb0-4755-414c-a680-016d513091ae",
    ),
    ParMemorama(
      id: "Ch'úuy",
      maya: "Ch'úuy",
      traduccion: 'Chara yucateca',
      imagen:
          "https://firebasestorage.googleapis.com/v0/b/mayitas-9bde2.firebasestorage.app/o/Memorama%2FYucas%2FCh'%C3%BAuy-SF.png?alt=media&token=2b130e11-9a33-4ffc-b0d3-94c5233d8c5f",
    ),
    ParMemorama(
      id: "Chak mo'ol",
      maya: "Chak mo'ol",
      traduccion: 'Flamenco rosa',
      imagen:
          'https://firebasestorage.googleapis.com/v0/b/mayitas-9bde2.firebasestorage.app/o/Memorama%2FYucas%2FChak%20mool-SF.png?alt=media&token=c6d628f7-b85b-4a60-98b4-abebe0fc57ea',
    ),
    ParMemorama(
      id: "K'isin",
      maya: "K'isin",
      traduccion: 'Mapache',
      imagen:
          "https://firebasestorage.googleapis.com/v0/b/mayitas-9bde2.firebasestorage.app/o/Memorama%2FYucas%2FK'isin-SF.png?alt=media&token=f53d7ae2-63be-4b90-8383-56dea31ac72b",
    ),
    ParMemorama(
      id: 'Kan',
      maya: 'Kan',
      traduccion: 'Boa',
      imagen:
          'https://firebasestorage.googleapis.com/v0/b/mayitas-9bde2.firebasestorage.app/o/Memorama%2FYucas%2FKan-SF.png?alt=media&token=dbde0a99-1d58-45cb-bb2a-47cbd1eb483e',
    ),
    ParMemorama(
      id: 'Kay',
      maya: 'Kay',
      traduccion: 'Pez',
      imagen:
          'https://firebasestorage.googleapis.com/v0/b/mayitas-9bde2.firebasestorage.app/o/Memorama%2FDomesticos%2FKay-SF.png?alt=media&token=6833ca88-7528-441d-90b7-44d380c4516f',
    ),
    ParMemorama(
      id: 'Kej',
      maya: 'Kej',
      traduccion: 'Venado cola blanca',
      imagen:
          'https://firebasestorage.googleapis.com/v0/b/mayitas-9bde2.firebasestorage.app/o/Memorama%2FYucas%2FKej-SF.png?alt=media&token=651d963a-1b0c-47d5-8615-690b4bf61123',
    ),
    ParMemorama(
      id: "Ma'ax",
      maya: "Ma'ax",
      traduccion: 'Mono araña',
      imagen:
          'https://firebasestorage.googleapis.com/v0/b/mayitas-9bde2.firebasestorage.app/o/Memorama%2FYucas%2FMaax-SF.png?alt=media&token=59ec0cc8-e116-467a-a33a-3bd8b22586fb',
    ),
    ParMemorama(
      id: 'Miis',
      maya: 'Miis',
      traduccion: 'Gato',
      imagen:
          'https://firebasestorage.googleapis.com/v0/b/mayitas-9bde2.firebasestorage.app/o/Memorama%2FDomesticos%2FMiis-SF.png?alt=media&token=97fb4345-790b-4333-86a0-293505fc1319',
    ),
    ParMemorama(
      id: 'Mukuy',
      maya: 'Mukuy',
      traduccion: 'Paloma',
      imagen:
          'https://firebasestorage.googleapis.com/v0/b/mayitas-9bde2.firebasestorage.app/o/Memorama%2FDomesticos%2FMukuy-SF.png?alt=media&token=ccadea8f-a1e4-4f9c-9ab4-58f0f2da71a5',
    ),
    ParMemorama(
      id: 'Och',
      maya: 'Och',
      traduccion: 'Zarigüeya',
      imagen:
          'https://firebasestorage.googleapis.com/v0/b/mayitas-9bde2.firebasestorage.app/o/Memorama%2FYucas%2FOch-SF.png?alt=media&token=a8264974-c2f3-4376-b240-ff370f31eeb3',
    ),
    ParMemorama(
      id: "Peek'",
      maya: "Peek'",
      traduccion: 'Perro',
      imagen:
          "https://firebasestorage.googleapis.com/v0/b/mayitas-9bde2.firebasestorage.app/o/Memorama%2FDomesticos%2FPeek'-SF.png?alt=media&token=568a540a-a89d-4330-b528-98760edf2b69",
    ),
    ParMemorama(
      id: "T'u'ul",
      maya: "T'u'ul",
      traduccion: 'Conejo',
      imagen:
          "https://firebasestorage.googleapis.com/v0/b/mayitas-9bde2.firebasestorage.app/o/Memorama%2FDomesticos%2FT'u'ul-SF.png?alt=media&token=19465bf2-af24-41b4-bf1c-d55d93310c7e",
    ),
    ParMemorama(
      id: "T'uut",
      maya: "T'uut",
      traduccion: 'Loro',
      imagen:
          "https://firebasestorage.googleapis.com/v0/b/mayitas-9bde2.firebasestorage.app/o/Memorama%2FDomesticos%2FT'uut'-SF.png?alt=media&token=bf059d1f-5ee5-4350-9fd0-329a9f5a47f0",
    ),
    ParMemorama(
      id: 'Toh',
      maya: 'Toh',
      traduccion: 'Pájaro toh',
      imagen:
          'https://firebasestorage.googleapis.com/v0/b/mayitas-9bde2.firebasestorage.app/o/Memorama%2FYucas%2FToh-SF.png?alt=media&token=82827d67-123f-40e6-8606-729b970c8262',
    ),
    ParMemorama(
      id: 'Tolok',
      maya: 'Tolok',
      traduccion: 'Iguana',
      imagen:
          'https://firebasestorage.googleapis.com/v0/b/mayitas-9bde2.firebasestorage.app/o/Memorama%2FYucas%2FTolok-SF.png?alt=media&token=bd3707fb-b833-4d97-afb2-74223b656796',
    ),
    ParMemorama(
      id: 'X-kaax',
      maya: 'X-kaax',
      traduccion: 'Gallina',
      imagen:
          'https://firebasestorage.googleapis.com/v0/b/mayitas-9bde2.firebasestorage.app/o/Memorama%2FDomesticos%2FX-kaax-SF.png?alt=media&token=3bb979e0-7307-41a6-b38f-4632ac3966f1',
    ),
    ParMemorama(
      id: 'Áak',
      maya: 'Áak',
      traduccion: 'Tortuga',
      imagen:
          'https://firebasestorage.googleapis.com/v0/b/mayitas-9bde2.firebasestorage.app/o/Memorama%2FDomesticos%2F%C3%81ak-SF.png?alt=media&token=67f2cd7c-3359-4d15-b717-3f25034ddecb',
    ),
  ];

  // ---------- Estado ----------

  final Random _random = Random();
  List<ParMemorama> _banco = List<ParMemorama>.from(_bancoRespaldo);
  List<_Carta> _cartas = [];
  int? _primera; // índice de la primera carta volteada del turno
  bool _bloqueado = false; // evita toques mientras se comparan las cartas
  bool _precargado = false;

  int _puntos = 0;
  int _errores = 0;
  int _parejasEncontradas = 0;
  bool _xpGuardado = false;
  Future<ResultadoXp?>? _futureXp;

  // El centro del encabezado solo muestra mensajes de acierto o error;
  // las instrucciones se muestran en una ventana flotante al entrar.
  String _mensaje = '';
  Color _colorMensaje = const Color(0xFF3D2918);
  Timer? _timerComparar;
  Timer? _timerMensaje;

  // Burbuja flotante con la traducción del par encontrado.
  String? _burbujaTraduccion;
  int _burbujaId = 0;
  Timer? _timerBurbuja;

  int get _totalPares => (filas * columnas) ~/ 2;

  @override
  void initState() {
    super.initState();
    _prepararPartida();
    _cargarAnimalesDesdeFirebase();
    AudioService.instance.reproducirMusica(musicaJuego);
    SystemChrome.setPreferredOrientations([
      DeviceOrientation.landscapeLeft,
      DeviceOrientation.landscapeRight,
    ]);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      mostrarInstruccionesJuego(
        context,
        titulo: 'Memorama Maya',
        icono: Icons.pets_rounded,
        color: const Color(0xFF5CC33A),
        pasos: const [
          'Toca dos cartas para voltearlas.',
          'Encuentra las parejas de animales iguales.',
          'Al juntar una pareja escucharás su nombre en maya y verás su traducción.',
        ],
      );
    });
  }

  /// Carga todos los animales (imagen, maya, traducción, pronunciación y audio)
  /// desde Realtime Database en `Vocabulario/Animales`.
  Future<void> _cargarAnimalesDesdeFirebase() async {
    try {
      final snapshot =
          await FirebaseDatabase.instance.ref('Vocabulario/Animales').get();
      if (!snapshot.exists || snapshot.value is! Map) return;

      final mapa = snapshot.value as Map<dynamic, dynamic>;
      final cargados = <ParMemorama>[];

      mapa.forEach((clave, raw) {
        if (raw is! Map) return;
        final id = clave.toString().trim();
        final maya = (raw['Maya'] ?? raw['maya'] ?? id).toString().trim();
        final traduccion =
            (raw['Traducción'] ?? raw['Traduccion'] ?? '').toString().trim();
        final imagen =
            (raw['Imagen'] ?? raw['imagen'] ?? '').toString().trim();
        final pronunciacion =
            (raw['Pronunciación'] ?? raw['Pronunciacion'] ?? '')
                .toString()
                .trim();
        final audio = (raw['Audio'] ?? raw['audio'] ?? '').toString().trim();

        if (maya.isNotEmpty && imagen.isNotEmpty) {
          cargados.add(
            ParMemorama(
              id: id.isNotEmpty ? id : maya,
              maya: maya,
              traduccion: traduccion,
              imagen: imagen,
              pronunciacion: pronunciacion,
              audio: audio,
            ),
          );
        }
      });

      if (cargados.length < _totalPares || !mounted) return;

      final porId = <String, ParMemorama>{for (final a in cargados) a.id: a};
      final partidaIniciada = _primera != null ||
          _parejasEncontradas > 0 ||
          _errores > 0 ||
          _cartas.any((c) => c.volteada || c.encontrada);

      setState(() {
        _banco = cargados;
        if (!partidaIniciada) {
          _prepararPartida();
        } else {
          // Si ya empezó a jugar, actualizamos los datos (audio/texto/imagen) en caliente.
          for (final carta in _cartas) {
            final actualizado = porId[carta.par.id];
            if (actualizado != null) {
              carta.par = actualizado;
            }
          }
        }
      });

      _precargarImagenesTablero();
    } catch (e) {
      debugPrint('JuegoMemorama: error al cargar Vocabulario/Animales: $e');
    }
  }

  void _precargarImagenesTablero() {
    if (!mounted) return;
    final vistas = <String>{};
    for (final c in _cartas) {
      final ruta = c.par.imagen;
      if (ruta.isEmpty || !vistas.add(ruta)) continue;
      final ImageProvider provider =
          (ruta.startsWith('http://') || ruta.startsWith('https://'))
              ? CachedNetworkImageProvider(ruta)
              : AssetImage(ruta);
      precacheImage(provider, context, onError: (_, _) {});
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Carga las imágenes de antemano para que no parpadeen al voltear.
    if (_precargado) return;
    _precargado = true;
    _precargarImagenesTablero();
    precacheImage(
      const AssetImage(imagenReverso),
      context,
      onError: (_, _) {},
    );
  }

  @override
  void dispose() {
    _timerComparar?.cancel();
    _timerMensaje?.cancel();
    _timerBurbuja?.cancel();
    AudioService.instance.detenerPronunciacion();
    AudioService.instance.reproducirMusica('music/menu.mp3');
    SystemChrome.setPreferredOrientations([
      DeviceOrientation.landscapeLeft,
      DeviceOrientation.landscapeRight,
    ]);
    super.dispose();
  }

  // ---------- Lógica ----------

  void _prepararPartida() {
    // Cada par se agrega dos veces y se revuelve todo el tablero.
    assert(
      (filas * columnas) % 2 == 0,
      'filas x columnas debe ser un número par',
    );
    assert(
      _banco.length >= _totalPares,
      'El banco necesita al menos $_totalPares imágenes',
    );

    // Se eligen al azar los animales de esta partida...
    final elegidos = (List<ParMemorama>.from(
      _banco,
    )..shuffle(_random)).take(_totalPares);

    // ...y cada uno se duplica para formar la pareja. Luego se revuelve todo.
    _cartas = [
      for (final p in elegidos) ...[_Carta(p), _Carta(p)],
    ]..shuffle(_random);

    _primera = null;
    _bloqueado = false;
    _puntos = 0;
    _errores = 0;
    _parejasEncontradas = 0;
    _xpGuardado = false;
    _futureXp = null;
    _mensaje = '';
    _colorMensaje = const Color(0xFF3D2918);
    _timerBurbuja?.cancel();
    _burbujaTraduccion = null;
  }

  void _reiniciar() {
    _timerComparar?.cancel();
    _timerMensaje?.cancel();
    AudioService.instance.detenerPronunciacion();
    setState(_prepararPartida);
    _precargarImagenesTablero();
  }

  void _tocarCarta(int i) {
    final carta = _cartas[i];
    if (_bloqueado || carta.volteada || carta.encontrada) return;

    HapticFeedback.selectionClick();

    // Primera carta del turno
    if (_primera == null) {
      setState(() {
        carta.volteada = true;
        _primera = i;
      });
      return;
    }

    // Segunda carta del turno
    final primera = _cartas[_primera!];

    setState(() {
      carta.volteada = true;
      _bloqueado = true;
    });

    if (primera.par.id == carta.par.id) {
      // ¡Acierto! Suena el audio del animal y aparece la burbuja con su traducción.
      HapticFeedback.lightImpact();
      AudioService.instance.reproducirPronunciacion(carta.par.audio);
      _mostrarBurbujaTraduccion(carta.par);
      _timerComparar?.cancel();
      _timerComparar = Timer(const Duration(milliseconds: 500), () {
        if (!mounted) return;
        setState(() {
          primera.encontrada = true;
          carta.encontrada = true;
          primera.volteada = false;
          carta.volteada = false;
          _primera = null;
          _bloqueado = false;
          _parejasEncontradas++;
          // Proporcional: al completar todos los pares se llega exactamente a 100.
          _puntos = (puntajeMaximo * _parejasEncontradas / _totalPares).round();
        });
        _ponerMensaje(
          '¡Muy bien! ¡Encontraste una pareja!',
          const Color(0xFF1B5E20),
        );
        if (_parejasEncontradas >= _totalPares) {
          // Guarda la XP de inmediato para que no se pierda si sale antes del diálogo.
          _guardarXpSiPendiente();
          _timerComparar = Timer(const Duration(milliseconds: 1800), () {
            if (mounted) _mostrarResultado();
          });
        }
      });
    } else {
      // Error: se voltean de nuevo después de un momento.
      HapticFeedback.mediumImpact();
      _errores++;
      _ponerMensaje('¡Casi! Intenta de nuevo.', const Color(0xFFB71C1C));
      _timerComparar?.cancel();
      _timerComparar = Timer(const Duration(milliseconds: 1000), () {
        if (!mounted) return;
        setState(() {
          primera.volteada = false;
          carta.volteada = false;
          _primera = null;
          _bloqueado = false;
        });
      });
    }
  }

  void _ponerMensaje(String texto, Color color) {
    _timerMensaje?.cancel();
    setState(() {
      _mensaje = texto;
      _colorMensaje = color;
    });
    _timerMensaje = Timer(const Duration(milliseconds: 2500), () {
      if (!mounted) return;
      setState(() {
        _mensaje = '';
        _colorMensaje = const Color(0xFF3D2918);
      });
    });
  }

  // Muestra la traducción del animal en una burbuja flotante por unos segundos.
  void _mostrarBurbujaTraduccion(ParMemorama par) {
    final texto = par.traduccion.trim().isNotEmpty ? par.traduccion : par.maya;
    _timerBurbuja?.cancel();
    setState(() {
      _burbujaTraduccion = texto;
      _burbujaId++;
    });
    _timerBurbuja = Timer(const Duration(milliseconds: 2200), () {
      if (mounted) setState(() => _burbujaTraduccion = null);
    });
  }

  // Las estrellas dependen de los errores, proporcional al número de pares.
  int get _estrellas {
    if (_errores <= _totalPares ~/ 2) return 3;
    if (_errores <= _totalPares) return 2;
    return 1;
  }

  Future<ResultadoXp?> _guardarXpSiPendiente() {
    if (_futureXp != null) return _futureXp!;
    final int xpGanados = _puntos;
    if (_xpGuardado || xpGanados <= 0) return Future<ResultadoXp?>.value(null);

    _futureXp = () async {
      try {
        final r = await ProgresoService.sumarExperiencia(xpGanados);
        if (r != null) {
          _xpGuardado = true;
        } else {
          _futureXp = null;
        }
        return r;
      } catch (e) {
        debugPrint('JuegoMemorama: error al guardar experiencia: $e');
        _futureXp = null;
        return null;
      }
    }();
    return _futureXp!;
  }

  Future<void> _mostrarResultado() async {
    final estrellas = _estrellas;
    final int xpGanados = _puntos;
    final ResultadoXp? resultado = await _guardarXpSiPendiente();

    if (!mounted) return;

    final String mensajeNivel = (resultado != null && resultado.subioDeNivel)
        ? '\n¡Subiste al nivel ${resultado.nivelNuevo}!'
        : '';

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (contexto) {
        return Dialog(
          backgroundColor: const Color(0xFFF7E0B0),
          // Poco margen para que quepa bien en pantalla horizontal.
          insetPadding: const EdgeInsets.symmetric(
            horizontal: 24,
            vertical: 12,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(24),
          ),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            // Si la pantalla es muy baja, el contenido se desliza en vez de salirse.
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    estrellas == 3 ? '¡Felicidades!' : '¡Muy bien!',
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: Color(0xFF59371E),
                      fontWeight: FontWeight.bold,
                      fontSize: 24,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      for (int i = 0; i < 3; i++)
                        Icon(
                          i < estrellas
                              ? Icons.star_rounded
                              : Icons.star_outline_rounded,
                          color: Colors.amber.shade700,
                          size: 38,
                        ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '¡Encontraste las $_totalPares parejas!\n'
                    'Puntos: $_puntos/$puntajeMaximo   ·   Errores: $_errores\n'
                    '+$xpGanados XP$mensajeNivel',
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 16,
                      color: Color(0xFF3D2918),
                      height: 1.3,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      TextButton(
                        onPressed: () {
                          Navigator.pop(contexto); // cierra el diálogo
                          Navigator.pop(context); // regresa al menú
                        },
                        child: const Text('Salir'),
                      ),
                      const SizedBox(width: 12),
                      ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF2FA4F5),
                          foregroundColor: Colors.white,
                        ),
                        onPressed: () {
                          Navigator.pop(contexto);
                          _reiniciar();
                        },
                        child: const Text('Jugar otra vez'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  // ---------- Widgets ----------

  Widget _botonCircular(double alto, IconData icono, VoidCallback onTap) {
    return InkWell(
      onTap: onTap,
      customBorder: const CircleBorder(),
      child: Container(
        width: alto * 0.7,
        height: alto * 0.7,
        decoration: BoxDecoration(
          color: const Color(0xFF3B2A1A),
          shape: BoxShape.circle,
          border: Border.all(color: const Color(0xFFFFD98A), width: 1.5),
        ),
        child: Icon(icono, color: const Color(0xFFFFE3A2), size: alto * 0.42),
      ),
    );
  }

  // Encabezado: regresar, título, mensaje, parejas, puntos y reiniciar.
  Widget _encabezado(double alto) {
    Widget insignia(Widget child) => Container(
      padding: EdgeInsets.symmetric(
        horizontal: alto * 0.2,
        vertical: alto * 0.08,
      ),
      decoration: BoxDecoration(
        color: const Color(0xFF3B2A1A),
        borderRadius: BorderRadius.circular(alto * 0.2),
        border: Border.all(color: const Color(0xFFFFD98A), width: 1.5),
      ),
      child: child,
    );

    return Container(
      height: alto,
      padding: EdgeInsets.symmetric(horizontal: alto * 0.15),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFFE0BE86), Color(0xFFC9A56F), Color(0xFFB0874B)],
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
        ),
        borderRadius: BorderRadius.circular(alto * 0.25),
        border: Border.all(color: const Color(0xFF7A5327), width: 3),
        boxShadow: const [
          BoxShadow(
            color: Colors.black45,
            blurRadius: 10,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        children: [
          _botonCircular(
            alto,
            Icons.arrow_back_rounded,
            () => Navigator.pop(context),
          ),
          SizedBox(width: alto * 0.15),
          Flexible(
            flex: 0,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: insignia(
                Text(
                  'Memorama Maya',
                  style: TextStyle(
                    fontSize: alto * 0.32,
                    fontWeight: FontWeight.bold,
                    color: const Color(0xFFFFE3A2),
                  ),
                ),
              ),
            ),
          ),
          SizedBox(width: alto * 0.15),
          Expanded(
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 250),
              // El mensaje se encoge solo si no cabe, así nunca se sale.
              child: FittedBox(
                key: ValueKey(_mensaje),
                fit: BoxFit.scaleDown,
                child: Text(
                  _mensaje,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: alto * 0.24,
                    fontWeight: FontWeight.w700,
                    color: _colorMensaje,
                  ),
                ),
              ),
            ),
          ),
          SizedBox(width: alto * 0.15),
          // Parejas encontradas
          insignia(
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.extension_rounded,
                  color: const Color(0xFFFFE3A2),
                  size: alto * 0.4,
                ),
                SizedBox(width: alto * 0.06),
                Text(
                  '$_parejasEncontradas/$_totalPares',
                  style: TextStyle(
                    fontSize: alto * 0.3,
                    fontWeight: FontWeight.bold,
                    color: const Color(0xFFFFE3A2),
                  ),
                ),
              ],
            ),
          ),
          SizedBox(width: alto * 0.1),
          // Puntos
          insignia(
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.star_rounded, color: Colors.amber, size: alto * 0.4),
                SizedBox(width: alto * 0.06),
                Text(
                  '$_puntos/$puntajeMaximo',
                  style: TextStyle(
                    fontSize: alto * 0.3,
                    fontWeight: FontWeight.bold,
                    color: const Color(0xFFFFE3A2),
                  ),
                ),
              ],
            ),
          ),
          SizedBox(width: alto * 0.1),
          _botonCircular(alto, Icons.refresh_rounded, _reiniciar),
        ],
      ),
    );
  }

  // Respaldo del reverso: se usa solo si no se encuentra la imagen trasera.
  Widget _reversoRespaldo(double lado) {
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: [Color(0xFF8A6238), Color(0xFF6B4423), Color(0xFF59371E)],
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
        ),
      ),
      child: Center(
        child: Icon(
          Icons.question_mark_rounded,
          color: const Color(0xFFFFE3A2),
          size: lado * 0.45,
        ),
      ),
    );
  }

  // Reverso de la carta (boca abajo): tu imagen "Tarjeta Detras Cuadrado".
  Widget _reverso(double lado) {
    final radio = lado * 0.14;
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radio),
        boxShadow: const [
          BoxShadow(color: Colors.black38, blurRadius: 5, offset: Offset(0, 3)),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(radio),
        child: Image.asset(
          imagenReverso,
          width: double.infinity,
          height: double.infinity,
          fit: BoxFit.cover,
          errorBuilder: (_, error, _) {
            // Si ves este mensaje en la consola, el nombre o la declaración
            // en pubspec.yaml de la imagen trasera no coincide.
            debugPrint(
              'Memorama: no se pudo cargar "$imagenReverso" -> $error',
            );
            return _reversoRespaldo(lado);
          },
        ),
      ),
    );
  }

  Widget _imagenAnimal(String ruta, double lado) {
    final fallback = FittedBox(
      child: Icon(
        Icons.image_rounded,
        color: const Color(0xFF8A6238),
        size: lado * 0.45,
      ),
    );

    if (ruta.startsWith('http://') || ruta.startsWith('https://')) {
      return CachedNetworkImage(
        imageUrl: ruta,
        width: double.infinity,
        height: double.infinity,
        fit: ajusteImagen,
        placeholder: (_, _) => Center(
          child: SizedBox(
            width: lado * 0.22,
            height: lado * 0.22,
            child: const CircularProgressIndicator(
              strokeWidth: 2,
              color: Color(0xFF8A6238),
            ),
          ),
        ),
        errorWidget: (_, _, _) => fallback,
      );
    }

    return Image.asset(
      ruta,
      width: double.infinity,
      height: double.infinity,
      fit: ajusteImagen,
      errorBuilder: (_, _, _) => fallback,
    );
  }

  // Frente de la carta: solo la imagen del animal (ya incluye su palabra en maya).
  Widget _frente(_Carta carta, double lado) {
    final encontrada = carta.encontrada;
    final radio = lado * 0.14;
    const grosorBorde = 3.0;

    return Container(
      decoration: BoxDecoration(
        color: encontrada ? const Color(0xFFD7F5D3) : const Color(0xFFFFF8E7),
        borderRadius: BorderRadius.circular(radio),
        border: Border.all(
          color: encontrada ? Colors.green.shade600 : const Color(0xFF8A6238),
          width: encontrada ? 4 : grosorBorde,
        ),
        boxShadow: const [
          BoxShadow(color: Colors.black38, blurRadius: 5, offset: Offset(0, 3)),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(max(0, radio - grosorBorde)),
        child: Padding(
          padding: EdgeInsets.all(lado * 0.01),
          child: Transform.scale(
            scale: zoomImagen,
            child: _imagenAnimal(carta.par.imagen, lado),
          ),
        ),
      ),
    );
  }

  // Carta con animación de giro.
  Widget _carta(int i, double lado) {
    final carta = _cartas[i];
    final mostrar = carta.volteada || carta.encontrada;

    return GestureDetector(
      onTap: () => _tocarCarta(i),
      child: TweenAnimationBuilder<double>(
        tween: Tween<double>(end: mostrar ? 1.0 : 0.0),
        duration: const Duration(milliseconds: 350),
        curve: Curves.easeInOut,
        builder: (context, v, _) {
          final mostrandoFrente = v > 0.5;
          return Transform(
            alignment: Alignment.center,
            transform: Matrix4.identity()
              ..setEntry(3, 2, 0.001)
              ..rotateY(v * pi),
            child: mostrandoFrente
                ? Transform(
                    // Se contra-gira para que la imagen no se vea al revés.
                    alignment: Alignment.center,
                    transform: Matrix4.identity()..rotateY(pi),
                    child: _frente(carta, lado),
                  )
                : _reverso(lado),
          );
        },
      ),
    );
  }

  // Tablero de 3 filas x 6 columnas, con cartas cuadradas y centrado.
  Widget _tablero() {
    return LayoutBuilder(
      builder: (context, c) {
        const grosorPanel = 3.0;
        final margen = c.maxHeight * 0.02;
        // Se descuentan el margen y el borde del panel para que no se salga.
        final reserva = (margen + grosorPanel) * 2;
        final anchoUtil = c.maxWidth - reserva;
        final altoUtil = c.maxHeight - reserva;

        // La separación entre cartas es el 7% del lado de la carta.
        const sepRel = 0.07;
        final ladoPorAncho = anchoUtil / (columnas + (columnas - 1) * sepRel);
        final ladoPorAlto = altoUtil / (filas + (filas - 1) * sepRel);
        final lado = min(ladoPorAncho, ladoPorAlto) * factorTamano;
        final sep = lado * sepRel;

        return Center(
          child: Container(
            padding: EdgeInsets.all(margen),
            decoration: BoxDecoration(
              color: const Color(0xFF3B2A1A).withValues(alpha: 0.45),
              borderRadius: BorderRadius.circular(lado * 0.22),
              border: Border.all(
                color: const Color(0xFF7A5327),
                width: grosorPanel,
              ),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (int f = 0; f < filas; f++) ...[
                  if (f > 0) SizedBox(height: sep),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      for (int col = 0; col < columnas; col++) ...[
                        if (col > 0) SizedBox(width: sep),
                        SizedBox(
                          width: lado,
                          height: lado,
                          child: _carta(f * columnas + col, lado),
                        ),
                      ],
                    ],
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF29452A),
      body: Stack(
        fit: StackFit.expand,
        children: [
          Image.asset(imagenFondo, fit: BoxFit.cover),
          Container(color: Colors.black.withValues(alpha: 0.10)),
          if (mostrarBordeInferior)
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
          // SafeArea solo arriba y abajo: así el contenido queda centrado
          // aunque el teléfono tenga muesca o barra de navegación en un lado.
          SafeArea(
            left: false,
            right: false,
            child: LayoutBuilder(
              builder: (context, c) {
                final w = c.maxWidth;
                final h = c.maxHeight;

                // Margen lateral IGUAL en ambos lados: el mayor de los dos
                // márgenes seguros (muesca/barra), para no quedar debajo de ellos.
                final seguro = MediaQuery.paddingOf(context);
                final margenLateral = w * 0.02 + max(seguro.left, seguro.right);
                final altoEncabezado = h * 0.14;
                // Con la franja inferior se deja más espacio abajo para no taparla.
                final margenInferior = mostrarBordeInferior
                    ? 28.0 + h * 0.01
                    : h * 0.03;
                final altoZona =
                    h - altoEncabezado - h * 0.02 - h * 0.02 - margenInferior;

                return Padding(
                  padding: EdgeInsets.fromLTRB(
                    margenLateral,
                    h * 0.02,
                    margenLateral,
                    margenInferior,
                  ),
                  child: Column(
                    children: [
                      _encabezado(altoEncabezado),
                      SizedBox(height: h * 0.02),
                      SizedBox(height: altoZona, child: _tablero()),
                    ],
                  ),
                );
              },
            ),
          ),

          // Burbuja flotante con la traducción del animal al encontrar un par.
          Positioned.fill(
            child: IgnorePointer(
              child: Align(
                alignment: const Alignment(0, 0.84),
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 280),
                  transitionBuilder: (child, anim) => FadeTransition(
                    opacity: anim,
                    child: ScaleTransition(
                      scale: Tween<double>(begin: 0.82, end: 1.0).animate(
                        CurvedAnimation(
                          parent: anim,
                          curve: Curves.easeOutBack,
                        ),
                      ),
                      child: child,
                    ),
                  ),
                  child: _burbujaTraduccion == null
                      ? const SizedBox.shrink()
                      : Container(
                          key: ValueKey('burbuja_$_burbujaId'),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 22,
                            vertical: 10,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFFFFF8E7),
                            borderRadius: BorderRadius.circular(28),
                            border: Border.all(
                              color: const Color(0xFF3F9A24),
                              width: 3,
                            ),
                            boxShadow: const [
                              BoxShadow(
                                color: Colors.black38,
                                blurRadius: 12,
                                offset: Offset(0, 4),
                              ),
                            ],
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(
                                Icons.volume_up_rounded,
                                color: Color(0xFF3F9A24),
                                size: 24,
                              ),
                              const SizedBox(width: 8),
                              Text(
                                _burbujaTraduccion!,
                                style: const TextStyle(
                                  color: Color(0xFF3D2918),
                                  fontSize: 22,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ],
                          ),
                        ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
