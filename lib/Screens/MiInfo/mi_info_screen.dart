import 'dart:async';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:Mayitas/Services/progreso_service.dart';

class _OpcionAvatar {
  final String nombre;
  final String url;
  const _OpcionAvatar(this.nombre, this.url);
}

/// Pantalla unificada de Perfil ("Mi Info") y Edición de Perfil.
///
/// - Usa imágenes locales únicamente de `assets/` (`FondoJuego.png`, `borde.png`).
/// - Conecta en tiempo real con `usuarios/<uid>` en Firebase Realtime Database.
/// - Calcula nivel y barra de progreso real mediante [ProgresoService].
/// - Permite cambiar foto de perfil (avatares mayas) y editar nombre, apellido,
///   edad y género (con íconos, sin imágenes locales) en la misma pantalla.
class MiInfoScreen extends StatefulWidget {
  const MiInfoScreen({super.key});

  @override
  State<MiInfoScreen> createState() => _MiInfoScreenState();
}

class _MiInfoScreenState extends State<MiInfoScreen> {
  // ---------- Assets (solo carpeta assets/) ----------
  static const String _imagenFondo = 'assets/Fondos/FondoJuego.png';
  static const String _imagenBorde = 'assets/Fondos/borde.png';

  // ---------- Rango de edad ----------
  static const int _edadMinima = 4;
  static const int _edadMaxima = 12;

  // ---------- Avatares de Firebase Storage ----------
  static const List<_OpcionAvatar> _avataresNino = [
    _OpcionAvatar(
      'Balam',
      'https://firebasestorage.googleapis.com/v0/b/mayitas-9bde2.firebasestorage.app/o/Logos%2FBalam.png?alt=media&token=02d927fe-72c7-41c6-9bd9-f9c454b7d025',
    ),
    _OpcionAvatar(
      'Keej',
      'https://firebasestorage.googleapis.com/v0/b/mayitas-9bde2.firebasestorage.app/o/Logos%2FKeej.png?alt=media&token=abc8dc3a-0009-454e-8419-a20ba9cf89c4',
    ),
    _OpcionAvatar(
      'Baats',
      'https://firebasestorage.googleapis.com/v0/b/mayitas-9bde2.firebasestorage.app/o/Logos%2FBaats.png?alt=media&token=46afb59d-6748-4f9c-9e25-b4ad57dfefa9',
    ),
    _OpcionAvatar(
      'Meekkoj',
      'https://firebasestorage.googleapis.com/v0/b/mayitas-9bde2.firebasestorage.app/o/Logos%2FMeekkoj.png?alt=media&token=10d8814d-54ae-45cc-aaef-f5fb79f06c0b',
    ),
  ];

  static const List<_OpcionAvatar> _avataresNina = [
    _OpcionAvatar(
      'Balam',
      'https://firebasestorage.googleapis.com/v0/b/mayitas-9bde2.firebasestorage.app/o/Logos%2FBalam%20M.png.jpg?alt=media&token=0af7e536-330d-49b0-aebd-b716c2bc8c9c',
    ),
    _OpcionAvatar(
      'Keej',
      'https://firebasestorage.googleapis.com/v0/b/mayitas-9bde2.firebasestorage.app/o/Logos%2FKeej%20M.png.jpg?alt=media&token=0bfe7d01-2352-40a8-944f-9da3ac986c9f',
    ),
    _OpcionAvatar(
      'Baats',
      'https://firebasestorage.googleapis.com/v0/b/mayitas-9bde2.firebasestorage.app/o/Logos%2FBaats%20M.png.jpg?alt=media&token=c07b86b3-9829-4e21-a576-9aeedc30aa16',
    ),
    _OpcionAvatar(
      'Meekkoj',
      'https://firebasestorage.googleapis.com/v0/b/mayitas-9bde2.firebasestorage.app/o/Logos%2FMeekkoj%20M.png.jpg?alt=media&token=e70a0d1f-7eae-40d4-a6b0-467474247919',
    ),
  ];

  // ---------- Colores del estilo Mayitas ----------
  static const Color _maderaOscura = Color(0xFF3B2A1A);
  static const Color _maderaBorde = Color(0xFF7A5327);
  static const Color _pergamino = Color(0xFFFFF6E2);
  static const Color _pergaminoBorde = Color(0xFFC49A61);
  static const Color _textoOscuro = Color(0xFF3D2918);
  static const Color _textoSecundario = Color(0xFF7A5327);
  static const Color _dorado = Color(0xFFFFD98A);

  // ---------- Estado de Firebase ----------
  StreamSubscription<DatabaseEvent>? _subPerfil;
  bool _cargando = true;
  bool _guardando = false;
  bool _editando = false;

  // Datos guardados en Firebase
  String _nombre = '';
  String _apellido = '';
  int _edad = 0;
  String _genero = 'Niño';
  String _avatarUrl = '';
  int _experiencia = 0;
  int _logros = 0;

  // Estado del formulario de edición
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final TextEditingController _nombreCtrl = TextEditingController();
  final TextEditingController _apellidoCtrl = TextEditingController();
  final TextEditingController _edadCtrl = TextEditingController();
  String _generoEdit = 'Niño';
  String _avatarEdit = '';

  String get _nombreCompleto {
    final partes = [
      if (_nombre.trim().isNotEmpty) _nombre.trim(),
      if (_apellido.trim().isNotEmpty) _apellido.trim(),
    ];
    if (partes.isNotEmpty) return partes.join(' ');
    final display = FirebaseAuth.instance.currentUser?.displayName?.trim();
    return (display != null && display.isNotEmpty) ? display : 'Explorador';
  }

  List<_OpcionAvatar> _avataresDeGenero(String genero) =>
      genero == 'Niña' ? _avataresNina : _avataresNino;

  @override
  void initState() {
    super.initState();
    SystemChrome.setPreferredOrientations([
      DeviceOrientation.landscapeLeft,
      DeviceOrientation.landscapeRight,
    ]);
    _escucharPerfil();
  }

  @override
  void dispose() {
    _subPerfil?.cancel();
    _nombreCtrl.dispose();
    _apellidoCtrl.dispose();
    _edadCtrl.dispose();
    SystemChrome.setPreferredOrientations([
      DeviceOrientation.landscapeLeft,
      DeviceOrientation.landscapeRight,
    ]);
    super.dispose();
  }

  // ---------- Firebase ----------

  void _escucharPerfil() {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      setState(() => _cargando = false);
      return;
    }

    final ref = FirebaseDatabase.instance.ref('usuarios/${user.uid}');
    _subPerfil = ref.onValue.listen(
      (event) {
        final raw = event.snapshot.value;
        final datos = raw is Map ? raw : <dynamic, dynamic>{};

        final nombre = _leerTexto(datos['nombre']);
        final apellido = _leerTexto(datos['apellido']);
        final edad = _leerEntero(datos['edad']);
        final generoRaw = _leerTexto(datos['genero']);
        final genero = generoRaw == 'Niña' ? 'Niña' : 'Niño';
        final avatar = _leerTexto(datos['avatar_url']);
        final experiencia = _leerEntero(datos['experiencia']);
        final logros = _leerEntero(datos['logros']) != 0
            ? _leerEntero(datos['logros'])
            : _leerEntero(datos['logros_desbloqueados']);

        if (!mounted) return;
        setState(() {
          _nombre = nombre;
          _apellido = apellido;
          _edad = edad;
          _genero = genero;
          _avatarUrl = avatar.isNotEmpty ? avatar : (user.photoURL ?? '');
          _experiencia = experiencia;
          _logros = logros;
          _cargando = false;
        });
      },
      onError: (Object error) {
        debugPrint('MiInfoScreen: error leyendo perfil: $error');
        if (mounted) setState(() => _cargando = false);
      },
    );
  }

  String _leerTexto(Object? valor) => (valor ?? '').toString().trim();

  int _leerEntero(Object? valor) {
    if (valor is num) return valor.toInt();
    if (valor is String) return int.tryParse(valor.trim()) ?? 0;
    return 0;
  }

  // ---------- Edición y guardado ----------

  void _entrarEdicion() {
    _nombreCtrl.text = _nombre;
    _apellidoCtrl.text = _apellido;
    _edadCtrl.text = _edad > 0 ? '$_edad' : '';
    _generoEdit = _genero;
    _avatarEdit = _avatarUrl.isNotEmpty
        ? _avatarUrl
        : _avataresDeGenero(_genero).first.url;

    setState(() => _editando = true);
  }

  void _cancelarEdicion() {
    FocusScope.of(context).unfocus();
    setState(() => _editando = false);
  }

  void _cambiarGeneroEdit(String nuevoGenero) {
    if (_generoEdit == nuevoGenero) return;

    final listaAnterior = _avataresDeGenero(_generoEdit);
    final listaNueva = _avataresDeGenero(nuevoGenero);

    // Si tenía elegido uno de los 4 animales mayas, pasa a su equivalente del otro género.
    final idx = listaAnterior.indexWhere((a) => a.url == _avatarEdit);
    final nuevoAvatar =
        idx >= 0 ? listaNueva[idx].url : listaNueva.first.url;

    setState(() {
      _generoEdit = nuevoGenero;
      _avatarEdit = nuevoAvatar;
    });
  }

  Future<void> _guardarPerfil() async {
    final form = _formKey.currentState;
    if (form == null || !form.validate()) return;

    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      _mostrarAviso('Inicia sesión para guardar cambios.');
      return;
    }

    FocusScope.of(context).unfocus();
    setState(() => _guardando = true);

    try {
      final edad = int.parse(_edadCtrl.text.trim());
      final avatarFinal = _avatarEdit.isNotEmpty
          ? _avatarEdit
          : _avataresDeGenero(_generoEdit).first.url;

      // update() solo cambia los campos del perfil y deja intactos experiencia, monedas y skins.
      await FirebaseDatabase.instance.ref('usuarios/${user.uid}').update({
        'nombre': _nombreCtrl.text.trim(),
        'apellido': _apellidoCtrl.text.trim(),
        'edad': edad,
        'genero': _generoEdit,
        'avatar_url': avatarFinal,
      });

      if (!mounted) return;
      setState(() {
        _guardando = false;
        _editando = false;
      });
      _mostrarAviso('¡Perfil actualizado!');
    } catch (e) {
      debugPrint('MiInfoScreen: error guardando perfil: $e');
      if (!mounted) return;
      setState(() => _guardando = false);
      _mostrarAviso('No se pudieron guardar los cambios. Intenta de nuevo.');
    }
  }

  Future<void> _guardarSoloAvatar(String nuevaUrl) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;

    try {
      await FirebaseDatabase.instance
          .ref('usuarios/${user.uid}')
          .update({'avatar_url': nuevaUrl});
      if (!mounted) return;
      _mostrarAviso('¡Foto de perfil actualizada!');
    } catch (e) {
      debugPrint('MiInfoScreen: error actualizando avatar: $e');
      if (mounted) _mostrarAviso('No se pudo cambiar la foto.');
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
              color: Color(0xFFFFF6E2),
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

  // ---------- Selector de foto de perfil ----------

  void _abrirSelectorAvatar({required bool guardarDirecto}) {
    final generoActivo = _editando ? _generoEdit : _genero;
    final lista = _avataresDeGenero(generoActivo);
    final urlActual = _editando ? _avatarEdit : _avatarUrl;

    showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          backgroundColor: _pergamino,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(24),
            side: const BorderSide(color: _maderaBorde, width: 3),
          ),
          title: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.photo_camera_rounded, color: _maderaBorde),
              const SizedBox(width: 8),
              Text(
                'Elige tu avatar ($generoActivo)',
                style: const TextStyle(
                  color: _textoOscuro,
                  fontWeight: FontWeight.bold,
                  fontSize: 20,
                ),
              ),
            ],
          ),
          content: SingleChildScrollView(
            child: Wrap(
              alignment: WrapAlignment.center,
              spacing: 16,
              runSpacing: 14,
              children: lista.map((opcion) {
                final seleccionado = opcion.url == urlActual;
                return GestureDetector(
                  onTap: () {
                    Navigator.of(dialogContext).pop();
                    if (guardarDirecto) {
                      _guardarSoloAvatar(opcion.url);
                    } else {
                      setState(() => _avatarEdit = opcion.url);
                    }
                  },
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Stack(
                        clipBehavior: Clip.none,
                        children: [
                          Container(
                            padding: const EdgeInsets.all(3),
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: seleccionado
                                    ? Colors.orange.shade700
                                    : _pergaminoBorde,
                                width: seleccionado ? 4 : 2,
                              ),
                              boxShadow: seleccionado
                                  ? [
                                      BoxShadow(
                                        color: Colors.orange
                                            .withValues(alpha: 0.45),
                                        blurRadius: 10,
                                        spreadRadius: 1,
                                      ),
                                    ]
                                  : null,
                            ),
                            child: _avatarCircular(opcion.url, tamano: 70),
                          ),
                          if (seleccionado)
                            Positioned(
                              right: -2,
                              bottom: -2,
                              child: Container(
                                padding: const EdgeInsets.all(4),
                                decoration: BoxDecoration(
                                  color: Colors.green.shade600,
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: Colors.white,
                                    width: 2,
                                  ),
                                ),
                                child: const Icon(
                                  Icons.check_rounded,
                                  size: 14,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        opcion.nombre,
                        style: TextStyle(
                          color: _textoOscuro,
                          fontWeight:
                              seleccionado ? FontWeight.w900 : FontWeight.w700,
                          fontSize: 14,
                        ),
                      ),
                    ],
                  ),
                );
              }).toList(),
            ),
          ),
          actionsAlignment: MainAxisAlignment.center,
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text(
                'Cerrar',
                style: TextStyle(
                  color: _maderaBorde,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  // ---------- Widgets reutilizables ----------

  Widget _avatarCircular(String url, {required double tamano}) {
    final fallback = Container(
      width: tamano,
      height: tamano,
      color: const Color(0xFFF2D6A1),
      child: Icon(
        Icons.person_rounded,
        color: _maderaBorde,
        size: tamano * 0.55,
      ),
    );

    return ClipOval(
      child: SizedBox(
        width: tamano,
        height: tamano,
        child: url.isEmpty
            ? fallback
            : CachedNetworkImage(
                imageUrl: url,
                fit: BoxFit.cover,
                placeholder: (_, _) => const Center(
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: _maderaBorde,
                  ),
                ),
                errorWidget: (_, _, _) => fallback,
              ),
      ),
    );
  }

  Widget _encabezado(double alto) {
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
        border: Border.all(color: _maderaBorde, width: 3),
        boxShadow: const [
          BoxShadow(color: Colors.black45, blurRadius: 8, offset: Offset(0, 4)),
        ],
      ),
      child: Row(
        children: [
          // Regresar / cancelar edición
          InkWell(
            onTap: _guardando
                ? null
                : () {
                    if (_editando) {
                      _cancelarEdicion();
                    } else {
                      Navigator.of(context).maybePop();
                    }
                  },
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
          const Spacer(),
          // Título
          Container(
            padding: EdgeInsets.symmetric(
              horizontal: alto * 0.4,
              vertical: alto * 0.1,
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
                  _editando ? Icons.edit_rounded : Icons.badge_rounded,
                  color: _dorado,
                  size: alto * 0.36,
                ),
                SizedBox(width: alto * 0.14),
                Text(
                  _editando ? 'Editar Perfil' : 'Mi Perfil',
                  style: TextStyle(
                    fontSize: alto * 0.34,
                    fontWeight: FontWeight.bold,
                    color: const Color(0xFFFFE3A2),
                  ),
                ),
              ],
            ),
          ),
          const Spacer(),
          // Acción derecha
          if (!_editando)
            ElevatedButton.icon(
              onPressed: _cargando ? null : _entrarEdicion,
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFFFF9800),
                foregroundColor: Colors.white,
                elevation: 3,
                padding: EdgeInsets.symmetric(
                  horizontal: alto * 0.28,
                  vertical: alto * 0.1,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(alto * 0.25),
                  side: const BorderSide(color: Color(0xFFFFE3A2), width: 1.5),
                ),
              ),
              icon: Icon(Icons.edit_rounded, size: alto * 0.32),
              label: Text(
                'Editar',
                style: TextStyle(
                  fontSize: alto * 0.26,
                  fontWeight: FontWeight.bold,
                ),
              ),
            )
          else
            SizedBox(width: alto * 0.72),
        ],
      ),
    );
  }

  Widget _tarjetaPergamino({required Widget child, EdgeInsets? padding}) {
    return Container(
      padding: padding ?? const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: _pergamino,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: _maderaBorde, width: 3),
        boxShadow: const [
          BoxShadow(color: Colors.black38, blurRadius: 8, offset: Offset(0, 4)),
        ],
      ),
      child: child,
    );
  }

  Widget _medallonIcono(IconData icono, Color color, double tamano) {
    return Container(
      width: tamano,
      height: tamano,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: color.withValues(alpha: 0.15),
        border: Border.all(color: color, width: 2.5),
      ),
      child: Icon(icono, color: color, size: tamano * 0.56),
    );
  }

  // ---------- MODO VISTA ----------

  Widget _vistaPerfil(double w, double h) {
    final info = ProgresoService.calcular(_experiencia);
    final esNina = _genero == 'Niña';
    final colorGenero =
        esNina ? const Color(0xFFD81B60) : const Color(0xFF1E88E5);
    final iconoGenero = esNina ? Icons.face_3_rounded : Icons.face_rounded;
    final avatarTam = (h * 0.36).clamp(72.0, 128.0);
    final faltan = info.xpNecesaria - info.xpEnNivel;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // ----- Columna izquierda: Avatar + nombre + nivel -----
        Expanded(
          flex: 4,
          child: _tarjetaPergamino(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                GestureDetector(
                  onTap: () => _abrirSelectorAvatar(guardarDirecto: true),
                  child: Stack(
                    clipBehavior: Clip.none,
                    children: [
                      Container(
                        padding: const EdgeInsets.all(4),
                        decoration: const BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: LinearGradient(
                            colors: [
                              Color(0xFFFFB74D),
                              Color(0xFFFF9800),
                              Color(0xFF8A6238),
                            ],
                          ),
                        ),
                        child: _avatarCircular(_avatarUrl, tamano: avatarTam),
                      ),
                      Positioned(
                        right: -2,
                        bottom: -2,
                        child: Container(
                          padding: const EdgeInsets.all(6),
                          decoration: BoxDecoration(
                            color: const Color(0xFFFF9800),
                            shape: BoxShape.circle,
                            border: Border.all(color: _pergamino, width: 2.5),
                          ),
                          child: const Icon(
                            Icons.photo_camera_rounded,
                            size: 16,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    _nombreCompleto,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w900,
                      color: _textoOscuro,
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  alignment: WrapAlignment.center,
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    // Chip de Nivel
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: _maderaOscura,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: _dorado, width: 1.5),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.star_rounded,
                            color: Colors.amber,
                            size: 16,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            'Nivel ${info.nivel}',
                            style: const TextStyle(
                              color: Color(0xFFFFE3A2),
                              fontWeight: FontWeight.bold,
                              fontSize: 13,
                            ),
                          ),
                        ],
                      ),
                    ),
                    // Chip de Género (solo ícono + texto)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: colorGenero.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: colorGenero, width: 1.5),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(iconoGenero, color: colorGenero, size: 16),
                          const SizedBox(width: 4),
                          Text(
                            _genero,
                            style: TextStyle(
                              color: colorGenero,
                              fontWeight: FontWeight.bold,
                              fontSize: 13,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        SizedBox(width: w * 0.02),

        // ----- Columna derecha: Experiencia + Edad + Logros -----
        Expanded(
          flex: 6,
          child: Column(
            children: [
              // Tarjeta grande de Experiencia y Progreso de Nivel
              Expanded(
                flex: 5,
                child: _tarjetaPergamino(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 12,
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Row(
                        children: [
                          _medallonIcono(
                            Icons.auto_awesome_rounded,
                            const Color(0xFFE68A00),
                            46,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  'Experiencia',
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w800,
                                    color: _textoSecundario,
                                  ),
                                ),
                                FittedBox(
                                  fit: BoxFit.scaleDown,
                                  alignment: Alignment.centerLeft,
                                  child: Text(
                                    '$_experiencia XP totales',
                                    style: const TextStyle(
                                      fontSize: 22,
                                      fontWeight: FontWeight.w900,
                                      color: _textoOscuro,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Text(
                            '${info.xpEnNivel} / ${info.xpNecesaria} XP',
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w800,
                              color: _textoSecundario,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(10),
                        child: LinearProgressIndicator(
                          value: info.progreso,
                          minHeight: 14,
                          backgroundColor: const Color(0xFFE4CFA3),
                          valueColor: const AlwaysStoppedAnimation<Color>(
                            Color(0xFF4CAF50),
                          ),
                        ),
                      ),
                      const SizedBox(height: 6),
                      Align(
                        alignment: Alignment.centerRight,
                        child: Text(
                          'Faltan $faltan XP para Nivel ${info.nivel + 1}',
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: _textoSecundario,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              SizedBox(height: h * 0.03),

              // Fila inferior: Edad + Logros
              Expanded(
                flex: 4,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(
                      child: _tarjetaPergamino(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 10,
                        ),
                        child: Row(
                          children: [
                            _medallonIcono(
                              Icons.cake_rounded,
                              const Color(0xFF2E7D32),
                              44,
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text(
                                    'Edad',
                                    style: TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w800,
                                      color: _textoSecundario,
                                    ),
                                  ),
                                  FittedBox(
                                    fit: BoxFit.scaleDown,
                                    alignment: Alignment.centerLeft,
                                    child: Text(
                                      _edad > 0 ? '$_edad años' : 'Sin definir',
                                      style: const TextStyle(
                                        fontSize: 21,
                                        fontWeight: FontWeight.w900,
                                        color: _textoOscuro,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    SizedBox(width: w * 0.02),
                    Expanded(
                      child: _tarjetaPergamino(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 10,
                        ),
                        child: Row(
                          children: [
                            _medallonIcono(
                              Icons.emoji_events_rounded,
                              const Color(0xFFD98200),
                              44,
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text(
                                    'Logros',
                                    style: TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w800,
                                      color: _textoSecundario,
                                    ),
                                  ),
                                  FittedBox(
                                    fit: BoxFit.scaleDown,
                                    alignment: Alignment.centerLeft,
                                    child: Text(
                                      '$_logros',
                                      style: const TextStyle(
                                        fontSize: 21,
                                        fontWeight: FontWeight.w900,
                                        color: _textoOscuro,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  // ---------- MODO EDICIÓN (EN LA MISMA PANTALLA) ----------

  InputDecoration _decoracionCampo(String etiqueta, IconData icono) {
    return InputDecoration(
      labelText: etiqueta,
      labelStyle: const TextStyle(
        color: _textoSecundario,
        fontWeight: FontWeight.w700,
      ),
      prefixIcon: Icon(icono, color: _maderaBorde, size: 20),
      filled: true,
      fillColor: Colors.white.withValues(alpha: 0.78),
      isDense: true,
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: _pergaminoBorde, width: 1.5),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: _pergaminoBorde, width: 1.5),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: Color(0xFFFF9800), width: 2),
      ),
      counterText: '',
    );
  }

  Widget _botonGeneroIcono({
    required String genero,
    required IconData icono,
    required Color colorActivo,
  }) {
    final activo = _generoEdit == genero;
    return Expanded(
      child: GestureDetector(
        onTap: () => _cambiarGeneroEdit(genero),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 6),
          decoration: BoxDecoration(
            color: activo
                ? colorActivo.withValues(alpha: 0.16)
                : Colors.white.withValues(alpha: 0.65),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: activo ? colorActivo : _pergaminoBorde,
              width: activo ? 2.5 : 1.5,
            ),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                icono,
                color: activo ? colorActivo : _textoSecundario,
                size: 20,
              ),
              const SizedBox(width: 6),
              Text(
                genero,
                style: TextStyle(
                  color: activo ? colorActivo : _textoOscuro,
                  fontWeight: FontWeight.w800,
                  fontSize: 14,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _vistaEdicion(double w, double h) {
    final avatarTam = (h * 0.30).clamp(66.0, 108.0);

    return Form(
      key: _formKey,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // ----- Izquierda: Foto de perfil + Género con íconos -----
          Expanded(
            flex: 4,
            child: _tarjetaPergamino(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    GestureDetector(
                      onTap: () => _abrirSelectorAvatar(guardarDirecto: false),
                      child: Stack(
                        clipBehavior: Clip.none,
                        children: [
                          Container(
                            padding: const EdgeInsets.all(4),
                            decoration: const BoxDecoration(
                              shape: BoxShape.circle,
                              gradient: LinearGradient(
                                colors: [
                                  Color(0xFFFFB74D),
                                  Color(0xFFFF9800),
                                  Color(0xFF8A6238),
                                ],
                              ),
                            ),
                            child: _avatarCircular(
                              _avatarEdit,
                              tamano: avatarTam,
                            ),
                          ),
                          Positioned(
                            right: -2,
                            bottom: -2,
                            child: Container(
                              padding: const EdgeInsets.all(6),
                              decoration: BoxDecoration(
                                color: const Color(0xFFFF9800),
                                shape: BoxShape.circle,
                                border:
                                    Border.all(color: _pergamino, width: 2.5),
                              ),
                              child: const Icon(
                                Icons.edit_rounded,
                                size: 15,
                                color: Colors.white,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 6),
                    TextButton.icon(
                      onPressed: () =>
                          _abrirSelectorAvatar(guardarDirecto: false),
                      style: TextButton.styleFrom(
                        foregroundColor: _maderaBorde,
                        visualDensity: VisualDensity.compact,
                      ),
                      icon: const Icon(Icons.photo_camera_rounded, size: 16),
                      label: const Text(
                        'Cambiar foto',
                        style: TextStyle(fontWeight: FontWeight.w800),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        _botonGeneroIcono(
                          genero: 'Niño',
                          icono: Icons.face_rounded,
                          colorActivo: const Color(0xFF1E88E5),
                        ),
                        const SizedBox(width: 8),
                        _botonGeneroIcono(
                          genero: 'Niña',
                          icono: Icons.face_3_rounded,
                          colorActivo: const Color(0xFFD81B60),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
          SizedBox(width: w * 0.02),

          // ----- Derecha: Formulario de datos + botones -----
          Expanded(
            flex: 6,
            child: _tarjetaPergamino(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              child: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: TextFormField(
                            controller: _nombreCtrl,
                            maxLength: 40,
                            style: const TextStyle(
                              color: _textoOscuro,
                              fontWeight: FontWeight.w700,
                            ),
                            decoration: _decoracionCampo(
                              'Nombre(s)',
                              Icons.person_rounded,
                            ),
                            validator: (v) {
                              if (v == null || v.trim().isEmpty) {
                                return 'Escribe tu nombre';
                              }
                              return null;
                            },
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: TextFormField(
                            controller: _apellidoCtrl,
                            maxLength: 40,
                            style: const TextStyle(
                              color: _textoOscuro,
                              fontWeight: FontWeight.w700,
                            ),
                            decoration: _decoracionCampo(
                              'Apellido(s)',
                              Icons.badge_outlined,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _edadCtrl,
                      keyboardType: TextInputType.number,
                      maxLength: 2,
                      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                      style: const TextStyle(
                        color: _textoOscuro,
                        fontWeight: FontWeight.w700,
                      ),
                      decoration: _decoracionCampo('Edad', Icons.cake_rounded),
                      validator: (v) {
                        final edad = int.tryParse((v ?? '').trim());
                        if (edad == null) return 'Escribe tu edad';
                        if (edad < _edadMinima || edad > _edadMaxima) {
                          return 'La edad debe estar entre $_edadMinima y $_edadMaxima años';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: _guardando ? null : _cancelarEdicion,
                            style: OutlinedButton.styleFrom(
                              foregroundColor: _maderaBorde,
                              side: const BorderSide(
                                color: _maderaBorde,
                                width: 2,
                              ),
                              padding: const EdgeInsets.symmetric(vertical: 12),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14),
                              ),
                            ),
                            icon: const Icon(Icons.close_rounded, size: 18),
                            label: const Text(
                              'Cancelar',
                              style: TextStyle(fontWeight: FontWeight.bold),
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: ElevatedButton.icon(
                            onPressed: _guardando ? null : _guardarPerfil,
                            style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFF4CAF50),
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(vertical: 12),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14),
                              ),
                            ),
                            icon: _guardando
                                ? const SizedBox(
                                    width: 16,
                                    height: 16,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: Colors.white,
                                    ),
                                  )
                                : const Icon(Icons.check_rounded, size: 18),
                            label: Text(
                              _guardando ? 'Guardando...' : 'Guardar',
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ---------- BUILD ----------

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF29452A),
      resizeToAvoidBottomInset: true,
      body: Stack(
        fit: StackFit.expand,
        children: [
          // Fondo desde assets/Fondos/
          Image.asset(_imagenFondo, fit: BoxFit.cover),
          Container(color: Colors.black.withValues(alpha: 0.20)),

          // Borde maya inferior desde assets/Fondos/
          const Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            height: 24,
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
                final altoEncabezado = (h * 0.16).clamp(48.0, 66.0);

                return Padding(
                  padding: EdgeInsets.fromLTRB(
                    w * 0.025,
                    h * 0.025,
                    w * 0.025,
                    28,
                  ),
                  child: Column(
                    children: [
                      _encabezado(altoEncabezado),
                      SizedBox(height: h * 0.03),
                      Expanded(
                        child: _cargando
                            ? const Center(
                                child: CircularProgressIndicator(
                                  color: _dorado,
                                ),
                              )
                            : AnimatedSwitcher(
                                duration: const Duration(milliseconds: 220),
                                child: KeyedSubtree(
                                  key: ValueKey(_editando),
                                  child: _editando
                                      ? _vistaEdicion(w, h)
                                      : _vistaPerfil(w, h),
                                ),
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
