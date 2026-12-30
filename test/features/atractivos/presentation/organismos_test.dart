import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_tourism_ar/core/constants/textos_app.dart';
import 'package:smart_tourism_ar/core/theme/tema_app.dart';
import 'package:smart_tourism_ar/features/atractivos/domain/entities/atractivo_turistico.dart';
import 'package:smart_tourism_ar/features/atractivos/presentation/adaptadores/narrador_voz.dart';
import 'package:smart_tourism_ar/features/atractivos/presentation/etiquetas_atractivo.dart';
import 'package:smart_tourism_ar/features/atractivos/presentation/organisms/acciones_proximas.dart';
import 'package:smart_tourism_ar/features/atractivos/presentation/organisms/controles_narracion.dart';
import 'package:smart_tourism_ar/features/atractivos/presentation/organisms/tarjeta_atractivo.dart';
import 'package:smart_tourism_ar/features/atractivos/presentation/viewmodels/estado_control_narracion.dart';
import 'package:smart_tourism_ar/features/atractivos/presentation/viewmodels/mensajes_narracion.dart';

Widget _app(Widget hijo) => MaterialApp(
  theme: TemaApp.claro,
  home: Scaffold(body: hijo),
);

ControlesNarracion _controles({
  EstadoNarracion fase = EstadoNarracion.inactivo,
  bool hayTexto = true,
  String? aviso,
  List<String>? llamadas,
}) {
  void anotar(String nombre) => llamadas?.add(nombre);
  return ControlesNarracion(
    fase: fase,
    hayTexto: hayTexto,
    aviso: aviso,
    alEscuchar: () => anotar('escuchar'),
    alPausar: () => anotar('pausar'),
    alReanudar: () => anotar('reanudar'),
    alDetener: () => anotar('detener'),
  );
}

void main() {
  group('ControlesNarracion', () {
    testWidgets('inactivo y con error ofrecen solo "Escuchar"', (tester) async {
      for (final fase in [EstadoNarracion.inactivo, EstadoNarracion.error]) {
        await tester.pumpWidget(_app(_controles(fase: fase)));

        expect(find.text(kBotonEscuchar), findsOneWidget);
        expect(find.text(kBotonPausar), findsNothing);
      }
    });

    testWidgets('narrando ofrece Pausar y Detener y anuncia el estado', (
      tester,
    ) async {
      final llamadas = <String>[];
      await tester.pumpWidget(
        _app(_controles(fase: EstadoNarracion.narrando, llamadas: llamadas)),
      );

      await tester.tap(find.text(kBotonPausar));
      await tester.tap(find.text(kBotonDetener));

      expect(llamadas, ['pausar', 'detener']);
      expect(find.text(kEstadoNarrando), findsOneWidget);
    });

    testWidgets('pausado ofrece Reanudar y Detener', (tester) async {
      final llamadas = <String>[];
      await tester.pumpWidget(
        _app(_controles(fase: EstadoNarracion.pausado, llamadas: llamadas)),
      );

      await tester.tap(find.text(kBotonReanudar));

      expect(llamadas, ['reanudar']);
      expect(find.text(kEstadoNarracionPausada), findsOneWidget);
    });

    testWidgets('sin texto deshabilita Escuchar y explica', (tester) async {
      final llamadas = <String>[];
      await tester.pumpWidget(
        _app(_controles(hayTexto: false, llamadas: llamadas)),
      );

      await tester.tap(find.text(kBotonEscuchar), warnIfMissed: false);

      expect(llamadas, isEmpty);
      expect(find.text(kNarracionNoDisponible), findsOneWidget);
    });

    testWidgets('muestra el aviso recibido como región viva', (tester) async {
      await tester.pumpWidget(_app(_controles(aviso: kAvisoSinVoz)));

      expect(find.text(kAvisoSinVoz), findsOneWidget);
    });
  });

  group('TarjetaAtractivo', () {
    testWidgets('muestra nombre, categoría y resumen y responde al toque', (
      tester,
    ) async {
      var toques = 0;
      await tester.pumpWidget(
        _app(
          TarjetaAtractivo(
            nombre: 'Panecillo',
            categoria: kCategoriaMonumento,
            resumen: 'Una colina con una virgen alada.',
            alPulsar: () => toques++,
          ),
        ),
      );

      expect(find.text('Panecillo'), findsOneWidget);
      expect(find.text(kCategoriaMonumento), findsOneWidget);
      await tester.tap(find.byType(TarjetaAtractivo));
      expect(toques, 1);
    });
  });

  group('AccionesProximas', () {
    testWidgets('las acciones están deshabilitadas y explicadas', (
      tester,
    ) async {
      await tester.pumpWidget(_app(const AccionesProximas()));

      expect(find.text(kBotonComoLlegar), findsOneWidget);
      expect(find.text(kBotonMarcarVisitado), findsOneWidget);
      expect(find.text(kAvisoAccionesProximas), findsOneWidget);
      expect(find.byType(OutlinedButton), findsNWidgets(2));
    });
  });

  group('textos de presentación', () {
    test('cada categoría tiene su etiqueta', () {
      expect({
        for (final c in CategoriaAtractivo.values) etiquetaCategoria(c),
      }, hasLength(CategoriaAtractivo.values.length));
    });

    test('cada aviso de narración tiene un mensaje distinto y no vacío', () {
      final mensajes = {
        for (final a in AvisoNarracion.values) mensajeAvisoNarracion(a),
      };

      expect(mensajes, hasLength(AvisoNarracion.values.length));
      expect(mensajes, everyElement(isNotEmpty));
    });

    test('el texto de las coordenadas usa 4 decimales', () {
      expect(
        textoCoordenadas(-0.215, -78.5075),
        'Coordenadas: -0.2150, -78.5075',
      );
    });
  });
}
