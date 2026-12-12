import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:Mayitas/Screens/MiInfo/estilo/imagenes_mi_info.dart';
import 'package:Mayitas/Screens/MiInfo/pantalla_editar_perfil_mi_info.dart';
import 'package:Mayitas/Screens/MiInfo/widgets/barra_inferior_mi_info.dart';
import 'package:Mayitas/Screens/MiInfo/widgets/titulo_editar_mi_info.dart';

/// Assets de `Mi Info` que existen en `assets/` y están empaquetados en Flutter.
const List<String> _assetsMiInfo = <String>[
  ImagenesMiInfo.fondo,
  ImagenesMiInfo.borde,
];

void main() {
  testWidgets('Los assets de Mi Info existen y Flutter los tiene empaquetados',
      (tester) async {
    for (final String archivo in _assetsMiInfo) {
      expect(File(archivo).existsSync(), isTrue, reason: 'Falta $archivo');
      final ByteData? datos =
          await tester.runAsync(() => rootBundle.load(archivo));
      expect(datos, isNotNull, reason: 'No se pudo cargar $archivo');
      expect(datos!.lengthInBytes, greaterThan(0),
          reason: '$archivo está vacío');
    }
  });

  testWidgets('El género solo ofrece Niño o Niña (sin leopardo)',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      const MaterialApp(
        home: PantallaEditarPerfilMiInfo(
          nombre: 'Pepito Pérez',
          edad: 8,
          avatarUrl: '',
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Niño'), findsOneWidget);
    expect(find.text('Niña'), findsOneWidget);
    expect(find.text('Leopardo'), findsNothing);
    expect(find.text('Avatar / Oochel'), findsNothing);
  });

  testWidgets('La pantalla de edición se dibuja en teléfono chico',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(320, 560));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      const MaterialApp(
        home: PantallaEditarPerfilMiInfo(
          nombre: 'Pepito Pérez',
          edad: 8,
          avatarUrl: '',
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(TituloEditarMiInfo), findsOneWidget);
    expect(find.text('Editar perfil'), findsOneWidget);
    expect(find.text('Pepito Pérez'), findsOneWidget);
    // "8" aparece en el campo y en su pista (que está oculta pero en el árbol).
    expect(find.text('8'), findsWidgets);
  });

  testWidgets('La barra de navegación no se desborda en teléfono chico',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(320, 560));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          bottomNavigationBar: BarraInferiorMiInfo(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Inicio'), findsOneWidget);
    expect(find.text('Juegos'), findsOneWidget);
    expect(find.text('Configuración'), findsOneWidget);
    expect(find.text('Mi Perfil'), findsOneWidget);
  });
}
