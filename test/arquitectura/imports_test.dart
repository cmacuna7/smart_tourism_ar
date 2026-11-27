// TC-116 / RNF-16: prueba de arquitectura (plan, sección 7.2).
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'reglas_imports.dart';

void main() {
  group('Código real de lib/', () {
    test('respeta las reglas de dependencias entre capas', () {
      final violaciones = <String>[];
      final archivos = Directory('lib')
          .listSync(recursive: true)
          .whereType<File>()
          .where((archivo) => archivo.path.endsWith('.dart'));
      for (final archivo in archivos) {
        final ruta = archivo.path.replaceAll(r'\', '/');
        violaciones.addAll(
          detectarViolaciones(ruta, archivo.readAsStringSync()),
        );
      }
      expect(violaciones, isEmpty, reason: violaciones.join('\n'));
    });
  });

  group('Detector con contenido sintético', () {
    const flutterImport = "import 'package:flutter/material.dart';";

    void esperaViolacion(String ruta, String contenido) {
      expect(detectarViolaciones(ruta, contenido), hasLength(1));
    }

    void esperaLimpio(String ruta, String contenido) {
      expect(detectarViolaciones(ruta, contenido), isEmpty);
    }

    test('domain no puede importar Flutter ni paquetes de plataforma', () {
      const ruta = 'lib/features/auth/domain/entities/usuario.dart';
      esperaViolacion(ruta, flutterImport);
      for (final paquete in [
        'firebase_auth/firebase_auth.dart',
        'cloud_firestore/cloud_firestore.dart',
        'sqflite/sqflite.dart',
        'dio/dio.dart',
        'flutter_riverpod/flutter_riverpod.dart',
      ]) {
        esperaViolacion(ruta, "import 'package:$paquete';");
      }
    });

    test('core/errors se trata como dominio puro', () {
      esperaViolacion('lib/core/errors/failure.dart', flutterImport);
      esperaLimpio(
        'lib/core/errors/failure.dart',
        "import 'dart:async';\n"
            "import 'package:smart_tourism_ar/core/errors/resultado.dart';",
      );
    });

    test(
      'domain no puede importar data ni presentation (también relativo)',
      () {
        const ruta = 'lib/features/auth/domain/usecases/iniciar_sesion.dart';
        esperaViolacion(
          ruta,
          "import 'package:smart_tourism_ar/features/auth/data/x.dart';",
        );
        esperaViolacion(ruta, "import '../../presentation/pages/x.dart';");
        esperaLimpio(ruta, "import '../entities/usuario.dart';");
      },
    );

    test('data no puede importar presentation, Riverpod ni app', () {
      const ruta = 'lib/features/auth/data/repositories/repo_impl.dart';
      esperaViolacion(
        ruta,
        "import 'package:smart_tourism_ar/features/auth/presentation/a.dart';",
      );
      esperaViolacion(
        ruta,
        "import 'package:flutter_riverpod/flutter_riverpod.dart';",
      );
      esperaViolacion(ruta, "import 'package:smart_tourism_ar/app/app.dart';");
      esperaLimpio(ruta, "import 'package:dio/dio.dart';");
    });

    test('presentation no importa data ni plugins, salvo en adaptadores', () {
      const pagina = 'lib/features/auth/presentation/pages/login_page.dart';
      const adaptador = 'lib/features/auth/presentation/adaptadores/cam.dart';
      const dataImport =
          "import 'package:smart_tourism_ar/features/auth/data/m.dart';";
      esperaViolacion(pagina, dataImport);
      esperaViolacion(pagina, "import 'package:camera/camera.dart';");
      esperaLimpio(pagina, flutterImport);
      esperaLimpio(adaptador, "import 'package:camera/camera.dart';");
      esperaViolacion(adaptador, dataImport);
    });

    test('atoms, molecules, organisms y templates no usan Riverpod', () {
      const riverpod =
          "import 'package:flutter_riverpod/flutter_riverpod.dart';";
      esperaViolacion('lib/core/ui/atoms/boton.dart', riverpod);
      esperaViolacion(
        'lib/features/auth/presentation/organisms/formulario.dart',
        riverpod,
      );
      esperaViolacion(
        'lib/features/auth/presentation/templates/plantilla.dart',
        "import 'package:smart_tourism_ar/features/auth/domain/usecases/a.dart';",
      );
      esperaLimpio(
        'lib/features/auth/presentation/pages/login_page.dart',
        riverpod,
      );
    });

    test('entre features solo se importa domain o *_dependencias.dart', () {
      const ruta = 'lib/features/visitas/presentation/pages/p.dart';
      const base = 'package:smart_tourism_ar/features/atractivos';
      esperaViolacion(ruta, "import '$base/data/models/m.dart';");
      esperaViolacion(ruta, "import '$base/presentation/pages/p.dart';");
      esperaLimpio(ruta, "import '$base/domain/entities/a.dart';");
      esperaLimpio(
        ruta,
        "import '$base/presentation/viewmodels/atractivos_dependencias.dart';",
      );
    });

    test('solo app/di puede importar data', () {
      const dataImport =
          "import 'package:smart_tourism_ar/features/auth/data/m.dart';";
      esperaViolacion('lib/app/router/app_router.dart', dataImport);
      esperaLimpio('lib/app/di/overrides_produccion.dart', dataImport);
    });
  });
}
