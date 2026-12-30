import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_tourism_ar/core/constants/textos_app.dart';
import 'package:smart_tourism_ar/core/errors/failure.dart';
import 'package:smart_tourism_ar/core/theme/tema_app.dart';
import 'package:smart_tourism_ar/core/ui/atoms/boton_circular.dart';
import 'package:smart_tourism_ar/features/atractivos/data/semilla/atractivos_semilla.dart';
import 'package:smart_tourism_ar/features/atractivos/domain/entities/atractivo_turistico.dart';
import 'package:smart_tourism_ar/features/atractivos/presentation/adaptadores/narrador_voz.dart';
import 'package:smart_tourism_ar/features/atractivos/presentation/pages/ficha_page.dart';
import 'package:smart_tourism_ar/features/atractivos/presentation/viewmodels/atractivos_dependencias.dart';

import '../../../../fakes/atractivo_repository_fake.dart';
import '../../../../fakes/datos_prueba.dart';
import '../../../../fakes/narrador_voz_fake.dart';

void main() {
  late AtractivoRepositoryFake repo;
  late NarradorVozFake narrador;
  late int volver;
  late int alCatalogo;
  late AtractivoTuristico basilica;

  setUp(() {
    basilica = atractivosSemilla.first;
    repo = AtractivoRepositoryFake(atractivos: [...atractivosSemilla]);
    narrador = NarradorVozFake();
    volver = 0;
    alCatalogo = 0;
  });

  Widget pagina(String id, {double escala = 1}) {
    return ProviderScope(
      overrides: [
        atractivoRepositoryProvider.overrideWithValue(repo),
        narradorVozProvider.overrideWith((ref) => narrador),
      ],
      child: MaterialApp(
        theme: TemaApp.claro,
        home: MediaQuery(
          data: MediaQueryData(
            size: const Size(400, 900),
            textScaler: TextScaler.linear(escala),
          ),
          child: FichaPage(
            id: id,
            alVolver: () => volver++,
            alIrAlCatalogo: () => alCatalogo++,
          ),
        ),
      ),
    );
  }

  Future<void> abrir(
    WidgetTester tester, {
    String? id,
    double escala = 1,
  }) async {
    tester.view.physicalSize = const Size(400, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(pagina(id ?? basilica.id, escala: escala));
    await tester.pumpAndSettle();
  }

  Finder boton(String texto) => find.ancestor(
    of: find.text(texto),
    matching: find.byWidgetPredicate((w) => w is ButtonStyleButton),
  );

  group('FichaPage: contenido (RF-02-E04)', () {
    testWidgets('muestra nombre, historia, cultura, datos clave y ubicación', (
      tester,
    ) async {
      await abrir(tester);
      await tester.scrollUntilVisible(
        find.text(kTituloDatosClave),
        300,
        scrollable: find.byType(Scrollable).first,
      );

      expect(find.text(basilica.nombre), findsOneWidget);
      expect(find.text(basilica.descripcionHistorica), findsOneWidget);
      expect(find.text(basilica.descripcionCultural), findsOneWidget);
      for (final dato in basilica.contenidoAr!.datosClave) {
        expect(find.text(dato), findsOneWidget);
      }
      expect(find.text(basilica.direccion!), findsOneWidget);
      expect(
        find.text(
          textoCoordenadas(
            basilica.ubicacion.latitud,
            basilica.ubicacion.longitud,
          ),
        ),
        findsOneWidget,
      );
    });

    testWidgets('el texto de la narración siempre está visible', (
      tester,
    ) async {
      await abrir(tester);
      await tester.scrollUntilVisible(
        find.text(basilica.textoNarracion),
        300,
        scrollable: find.byType(Scrollable).first,
      );

      expect(find.text(basilica.textoNarracion), findsOneWidget);
    });

    testWidgets('no consulta la red: la ficha sale de la caché', (
      tester,
    ) async {
      await abrir(tester);

      expect(repo.refrescos, 0);
    });

    testWidgets('Ver en AR, Cómo llegar, visitado y favorito: próximamente', (
      tester,
    ) async {
      final semantica = tester.ensureSemantics();
      await abrir(tester);
      await tester.scrollUntilVisible(
        boton(kBotonComoLlegar),
        300,
        scrollable: find.byType(Scrollable).first,
      );

      for (final texto in [
        kBotonVerEnAr,
        kBotonComoLlegar,
        kBotonMarcarVisitado,
      ]) {
        expect(
          tester.widget<ButtonStyleButton>(boton(texto)).onPressed,
          isNull,
          reason: texto,
        );
      }
      expect(find.text(kAvisoAccionesProximas), findsOneWidget);
      expect(find.bySemanticsLabel(kEtiquetaFavorito), findsOneWidget);
      semantica.dispose();
    });

    testWidgets('el botón atrás avisa a quien compone la página', (
      tester,
    ) async {
      await abrir(tester);

      await tester.tap(find.byType(BotonCircular).first);
      await tester.pump();

      expect(volver, 1);
    });
  });

  group('FichaPage: estados', () {
    testWidgets('id inexistente: "no encontrado" sin detalles internos', (
      tester,
    ) async {
      await abrir(tester, id: 'no_existe');

      expect(find.text(kTituloAtractivoNoEncontrado), findsOneWidget);
      expect(find.textContaining('no_existe'), findsNothing);
      expect(find.textContaining('Failure'), findsNothing);

      await tester.tap(find.text(kBotonVolverAlCatalogo));
      expect(alCatalogo, 1);
    });

    testWidgets('atractivo inactivo: "no encontrado"', (tester) async {
      repo.local = [atractivoPrueba(id: 'dado_baja', activo: false)];

      await abrir(tester, id: 'dado_baja');

      expect(find.text(kTituloAtractivoNoEncontrado), findsOneWidget);
    });

    testWidgets('error de lectura: mensaje recuperable y reintento', (
      tester,
    ) async {
      repo.falloLectura = const AlmacenamientoFailure();
      await abrir(tester);
      expect(find.text(kTituloErrorFicha), findsOneWidget);

      repo.falloLectura = null;
      await tester.tap(find.text(kBotonReintentar));
      await tester.pumpAndSettle();

      expect(find.text(basilica.nombre), findsOneWidget);
    });
  });

  group('FichaPage: narración (RF-05)', () {
    testWidgets('RF-05-E01/E02: escuchar, pausar, reanudar y detener', (
      tester,
    ) async {
      await abrir(tester);
      await tester.scrollUntilVisible(
        boton(kBotonEscuchar),
        300,
        scrollable: find.byType(Scrollable).first,
      );

      await tester.tap(boton(kBotonEscuchar));
      await tester.pumpAndSettle();
      expect(narrador.textosHablados, [basilica.textoNarracion]);
      expect(boton(kBotonPausar), findsOneWidget);
      expect(find.text(kEstadoNarrando), findsOneWidget);

      await tester.tap(boton(kBotonPausar));
      await tester.pumpAndSettle();
      expect(boton(kBotonReanudar), findsOneWidget);
      expect(find.text(kEstadoNarracionPausada), findsOneWidget);

      await tester.tap(boton(kBotonReanudar));
      await tester.pumpAndSettle();
      expect(boton(kBotonPausar), findsOneWidget);

      await tester.tap(boton(kBotonDetener));
      await tester.pumpAndSettle();
      expect(boton(kBotonEscuchar), findsOneWidget);
    });

    testWidgets('A-12: en API 24-25 pausar detiene y avisa', (tester) async {
      narrador.pausaSoportada = false;
      await abrir(tester);
      await tester.scrollUntilVisible(
        boton(kBotonEscuchar),
        300,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(boton(kBotonEscuchar));
      await tester.pumpAndSettle();

      await tester.tap(boton(kBotonPausar));
      await tester.pumpAndSettle();

      expect(find.text(kAvisoPausaNoDisponible), findsOneWidget);
      expect(boton(kBotonEscuchar), findsOneWidget);
    });

    testWidgets(
      'RF-05-E03: sin voz en español avisa y el texto sigue visible',
      (tester) async {
        narrador.fallo = FalloNarracion.sinVoz;
        await abrir(tester);
        await tester.scrollUntilVisible(
          boton(kBotonEscuchar),
          300,
          scrollable: find.byType(Scrollable).first,
        );

        await tester.tap(boton(kBotonEscuchar));
        await tester.pumpAndSettle();

        expect(find.text(kAvisoSinVoz), findsOneWidget);
        expect(find.text(basilica.textoNarracion), findsOneWidget);
        expect(boton(kBotonEscuchar), findsOneWidget);
      },
    );

    testWidgets('RF-05-E04: sin texto, Escuchar deshabilitado y explicado', (
      tester,
    ) async {
      repo.local = [_sinNarracion()];

      await abrir(tester, id: 'sin_narracion');
      await tester.scrollUntilVisible(
        boton(kBotonEscuchar),
        300,
        scrollable: find.byType(Scrollable).first,
      );

      expect(
        tester.widget<ButtonStyleButton>(boton(kBotonEscuchar)).onPressed,
        isNull,
      );
      expect(find.text(kNarracionNoDisponible), findsOneWidget);
    });

    testWidgets('RF-05-E05: al salir de la ficha se detiene la voz', (
      tester,
    ) async {
      await abrir(tester);
      await tester.scrollUntilVisible(
        boton(kBotonEscuchar),
        300,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(boton(kBotonEscuchar));
      await tester.pumpAndSettle();
      final antes = narrador.detenciones;

      await tester.pumpWidget(
        const MaterialApp(home: Scaffold(body: Text('otra pantalla'))),
      );
      await tester.pumpAndSettle();

      expect(narrador.detenciones, greaterThan(antes));
    });
  });

  group('FichaPage: accesibilidad', () {
    testWidgets('áreas táctiles, etiquetas y contraste', (tester) async {
      final semantica = tester.ensureSemantics();
      await abrir(tester);

      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      await expectLater(tester, meetsGuideline(textContrastGuideline));
      semantica.dispose();
    });

    testWidgets('accesibilidad con la narración en curso', (tester) async {
      final semantica = tester.ensureSemantics();
      await abrir(tester);
      await tester.scrollUntilVisible(
        boton(kBotonEscuchar),
        300,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(boton(kBotonEscuchar));
      await tester.pumpAndSettle();

      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      await expectLater(tester, meetsGuideline(textContrastGuideline));
      semantica.dispose();
    });

    testWidgets('la imagen tiene descripción y el nombre es un encabezado', (
      tester,
    ) async {
      final semantica = tester.ensureSemantics();
      await abrir(tester);

      expect(
        find.bySemanticsLabel(descripcionFotoAtractivo(basilica.nombre)),
        findsOneWidget,
      );
      expect(
        tester.getSemantics(find.text(basilica.nombre)),
        matchesSemantics(label: basilica.nombre, isHeader: true),
      );
      semantica.dispose();
    });

    testWidgets('texto al 130 % sin desbordes', (tester) async {
      await abrir(tester, escala: 1.3);
      await tester.scrollUntilVisible(
        boton(kBotonComoLlegar),
        300,
        scrollable: find.byType(Scrollable).first,
      );

      expect(tester.takeException(), isNull);
    });

    testWidgets('no encontrado: contraste y áreas táctiles', (tester) async {
      final semantica = tester.ensureSemantics();
      await abrir(tester, id: 'no_existe');

      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      await expectLater(tester, meetsGuideline(textContrastGuideline));
      semantica.dispose();
    });
  });
}

AtractivoTuristico _sinNarracion() => AtractivoTuristico(
  id: 'sin_narracion',
  nombre: 'Sin Narración',
  descripcionHistorica: 'Historia',
  descripcionCultural: '',
  categoria: CategoriaAtractivo.monumento,
  ubicacion: atractivosSemilla.first.ubicacion,
  imagenes: const [],
  textoNarracion: '',
  idioma: 'es',
  activo: true,
  version: 1,
  fechaActualizacionUtc: DateTime.utc(2026, 11),
);
