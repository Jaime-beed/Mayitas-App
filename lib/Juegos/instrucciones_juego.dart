import 'package:flutter/material.dart';

/// Ventana flotante con las instrucciones de un juego.
///
/// Se muestra una sola vez al entrar al módulo. Uso típico en `initState`:
///
/// ```dart
/// WidgetsBinding.instance.addPostFrameCallback((_) {
///   if (mounted) mostrarInstruccionesJuego(context, titulo: '...', pasos: [...]);
/// });
/// ```
Future<void> mostrarInstruccionesJuego(
  BuildContext context, {
  required String titulo,
  required List<String> pasos,
  IconData icono = Icons.lightbulb_rounded,
  Color color = const Color(0xFF2FA4F5),
}) {
  return showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (contexto) {
      return Dialog(
        backgroundColor: const Color(0xFFF7E0B0),
        insetPadding: const EdgeInsets.symmetric(horizontal: 40, vertical: 16),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
          side: const BorderSide(color: Color(0xFF7A5327), width: 3),
        ),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 14),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(6),
                      decoration: BoxDecoration(
                        color: color,
                        shape: BoxShape.circle,
                      ),
                      child: Icon(icono, color: Colors.white, size: 22),
                    ),
                    const SizedBox(width: 10),
                    Flexible(
                      child: Text(
                        titulo,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: Color(0xFF59371E),
                          fontWeight: FontWeight.bold,
                          fontSize: 22,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                for (int i = 0; i < pasos.length; i++)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          width: 24,
                          height: 24,
                          alignment: Alignment.center,
                          decoration: const BoxDecoration(
                            color: Color(0xFF3B2A1A),
                            shape: BoxShape.circle,
                          ),
                          child: Text(
                            '${i + 1}',
                            style: const TextStyle(
                              color: Color(0xFFFFE3A2),
                              fontWeight: FontWeight.bold,
                              fontSize: 13,
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            pasos[i],
                            style: const TextStyle(
                              color: Color(0xFF3D2918),
                              fontSize: 16,
                              height: 1.3,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                const SizedBox(height: 6),
                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: color,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 24,
                      vertical: 10,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                  ),
                  onPressed: () => Navigator.pop(contexto),
                  icon: const Icon(Icons.play_arrow_rounded),
                  label: const Text(
                    '¡A jugar!',
                    style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    },
  );
}
