import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_tourism_ar/core/constants/textos_app.dart';
import 'package:smart_tourism_ar/core/theme/tema_app.dart';
import 'package:smart_tourism_ar/core/theme/tokens.dart';
import 'package:smart_tourism_ar/core/ui/atoms/boton_circular.dart';
import 'package:smart_tourism_ar/core/ui/atoms/etiqueta_pildora.dart';
import 'package:smart_tourism_ar/core/ui/atoms/imagen_con_marcador.dart';
import 'package:smart_tourism_ar/core/ui/molecules/aviso_informativo.dart';
import 'package:smart_tourism_ar/core/ui/molecules/campo_busqueda.dart';
import 'package:smart_tourism_ar/core/ui/molecules/fila_icono_texto.dart';
import 'package:smart_tourism_ar/core/ui/molecules/lista_puntos.dart';
import 'package:smart_tourism_ar/core/ui/organisms/estado_con_accion.dart';
import 'package:smart_tourism_ar/core/ui/templates/plantilla_cabecera_hoja.dart';

const String _assetReal =
    'assets/imagenes/atractivos/basilica_voto_nacional.jpg';

Widget _app(Widget hijo, {double escala = 1}) => MaterialApp(
  theme: TemaApp.claro,
  home: MediaQuery(
    data: MediaQueryData(textScaler: TextScaler.linear(escala)),
    child: Scaffold(body: hijo),
  ),
);

/// Avanza unos fotogramas para que fallen las imágenes (sin esperas reales).
Future<void> _cargarImagenes(WidgetTester tester) async {
  for (var i = 0; i < 5; i++) {
    await tester.pump();
  }
}

void main() {
  group('ImagenConMarcador', () {
    testWidgets('muestra el asset empaquetado con decodificación acotada', (
      tester,
    ) async {
      await tester.pumpWidget(
        _app(
          const ImagenConMarcador(
            descripcion: 'Foto de la Basílica',
            rutaAsset: _assetReal,
            anchoDecodificacion: kAnchoDecodificacionTarjeta,
            alto: 120,
          ),
        ),
      );
      await _cargarImagenes(tester);

      final imagen = tester.widget<Image>(find.byType(Image));
      expect(imagen.image, isA<ResizeImage>());
      expect(find.byIcon(Icons.landscape), findsNothing);
    });

    testWidgets('sin asset ni red muestra el marcador, sin fallo', (
      tester,
    ) async {
      await tester.pumpWidget(
        _app(
          const ImagenConMarcador(
            descripcion: 'Foto',
            rutaAsset: 'assets/imagenes/atractivos/no_existe.jpg',
            anchoDecodificacion: 100,
          ),
        ),
      );
      await _cargarImagenes(tester);

      expect(find.byIcon(Icons.landscape), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('con URL rota (sin red) muestra el marcador', (tester) async {
      await tester.pumpWidget(
        _app(
          const ImagenConMarcador(
            descripcion: 'Foto',
            url: 'https://ejemplo.invalid/foto.jpg',
            anchoDecodificacion: 100,
          ),
        ),
      );
      await _cargarImagenes(tester);

      expect(find.byIcon(Icons.landscape), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('si falta el asset, prueba la URL y luego el marcador', (
      tester,
    ) async {
      await tester.pumpWidget(
        _app(
          const ImagenConMarcador(
            descripcion: 'Foto',
            rutaAsset: 'assets/no_existe.jpg',
            url: 'https://ejemplo.invalid/foto.jpg',
            anchoDecodificacion: 100,
          ),
        ),
      );
      await _cargarImagenes(tester);
      await _cargarImagenes(tester);

      expect(find.byIcon(Icons.landscape), findsOneWidget);
    });

    testWidgets('sin fuentes muestra el marcador', (tester) async {
      await tester.pumpWidget(
        _app(
          const ImagenConMarcador(
            descripcion: 'Foto',
            anchoDecodificacion: 100,
          ),
        ),
      );

      expect(find.byIcon(Icons.landscape), findsOneWidget);
    });

    testWidgets('expone la descripción como imagen accesible', (tester) async {
      final semantica = tester.ensureSemantics();
      await tester.pumpWidget(
        _app(
          const ImagenConMarcador(
            descripcion: 'Foto de la Basílica',
            anchoDecodificacion: 100,
          ),
        ),
      );

      expect(find.bySemanticsLabel('Foto de la Basílica'), findsOneWidget);
      semantica.dispose();
    });
  });

  group('BotonCircular', () {
    testWidgets('mide 48 dp, tiene etiqueta y responde al toque', (
      tester,
    ) async {
      var toques = 0;
      await tester.pumpWidget(
        _app(
          Center(
            child: BotonCircular(
              icono: Icons.arrow_back,
              etiqueta: kEtiquetaAtras,
              alPulsar: () => toques++,
            ),
          ),
        ),
      );

      expect(tester.getSize(find.byType(BotonCircular)).width, 48);
      await tester.tap(find.byType(BotonCircular));
      expect(toques, 1);
      expect(find.bySemanticsLabel(kEtiquetaAtras), findsOneWidget);
    });

    testWidgets('deshabilitado no responde y explica por qué', (tester) async {
      final semantica = tester.ensureSemantics();
      await tester.pumpWidget(
        _app(
          const Center(
            child: BotonCircular(
              icono: Icons.favorite_border,
              etiqueta: kEtiquetaFavorito,
              pista: kHintDisponibleProximamente,
              alPulsar: null,
            ),
          ),
        ),
      );

      expect(
        tester.getSemantics(find.byType(BotonCircular)),
        matchesSemantics(
          label: kEtiquetaFavorito,
          hint: kHintDisponibleProximamente,
          isButton: true,
          hasEnabledState: true,
        ),
      );
      semantica.dispose();
    });
  });

  group('CampoBusqueda', () {
    testWidgets('el botón borrar aparece con texto y lo limpia', (
      tester,
    ) async {
      final controlador = TextEditingController();
      addTearDown(controlador.dispose);
      var limpiado = 0;
      String? ultimo;
      await tester.pumpWidget(
        _app(
          CampoBusqueda(
            controlador: controlador,
            etiqueta: kEtiquetaBuscarAtractivo,
            alCambiar: (t) => ultimo = t,
            alLimpiar: () {
              controlador.clear();
              limpiado++;
            },
          ),
        ),
      );
      expect(find.byTooltip(kLimpiarBusqueda), findsNothing);

      await tester.enterText(find.byType(TextField), 'basílica');
      await tester.pump();
      expect(ultimo, 'basílica');
      expect(find.byTooltip(kLimpiarBusqueda), findsOneWidget);

      await tester.tap(find.byTooltip(kLimpiarBusqueda));
      await tester.pump();

      expect(limpiado, 1);
      expect(find.byTooltip(kLimpiarBusqueda), findsNothing);
    });
  });

  group('moléculas y átomos de texto', () {
    testWidgets('AvisoInformativo es una región viva con el mensaje', (
      tester,
    ) async {
      final semantica = tester.ensureSemantics();
      await tester.pumpWidget(
        _app(const AvisoInformativo(mensaje: kAvisoCatalogoSinConexion)),
      );

      expect(find.text(kAvisoCatalogoSinConexion), findsOneWidget);
      expect(
        tester.getSemantics(find.byType(AvisoInformativo)),
        matchesSemantics(label: kAvisoCatalogoSinConexion, isLiveRegion: true),
      );
      semantica.dispose();
    });

    testWidgets(
      'EtiquetaPildora, FilaIconoTexto y ListaPuntos muestran su texto',
      (tester) async {
        await tester.pumpWidget(
          _app(
            const Column(
              children: [
                EtiquetaPildora(texto: 'Monumento'),
                FilaIconoTexto(icono: Icons.place, texto: 'Quito'),
                ListaPuntos(elementos: ['Uno', 'Dos']),
              ],
            ),
          ),
        );

        for (final texto in ['Monumento', 'Quito', 'Uno', 'Dos']) {
          expect(find.text(texto), findsOneWidget);
        }
      },
    );
  });

  group('EstadoConAccion', () {
    testWidgets('con acción muestra el botón y lo invoca', (tester) async {
      var acciones = 0;
      await tester.pumpWidget(
        _app(
          EstadoConAccion(
            icono: Icons.cloud_off,
            titulo: 'Título',
            mensaje: 'Mensaje',
            textoAccion: kBotonReintentar,
            alAccionar: () => acciones++,
          ),
        ),
      );

      await tester.tap(find.text(kBotonReintentar));

      expect(acciones, 1);
    });

    testWidgets('sin acción no muestra botón', (tester) async {
      await tester.pumpWidget(
        _app(
          const EstadoConAccion(
            icono: Icons.cloud_off,
            titulo: 'Título',
            mensaje: 'Mensaje',
          ),
        ),
      );

      expect(find.byType(FilledButton), findsNothing);
    });
  });

  group('PlantillaCabeceraHoja', () {
    testWidgets('compone imagen, botones, hoja y barra de acción', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: TemaApp.claro,
          home: const PlantillaCabeceraHoja(
            imagen: ColoredBox(color: Colors.grey),
            botonesSuperiores: Text('botones'),
            contenido: Text('contenido'),
            barraAccion: Text('acción'),
          ),
        ),
      );

      expect(find.text('botones'), findsOneWidget);
      expect(find.text('contenido'), findsOneWidget);
      expect(find.text('acción'), findsOneWidget);
    });

    testWidgets('sin barra de acción no la dibuja y no desborda a 130 %', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: TemaApp.claro,
          home: MediaQuery(
            data: const MediaQueryData(
              size: Size(400, 800),
              textScaler: TextScaler.linear(1.3),
            ),
            child: PlantillaCabeceraHoja(
              imagen: const ColoredBox(color: Colors.grey),
              botonesSuperiores: const Text('botones'),
              contenido: Column(
                children: [for (var i = 0; i < 40; i++) Text('línea $i')],
              ),
            ),
          ),
        ),
      );

      expect(tester.takeException(), isNull);
      expect(find.text('botones'), findsOneWidget);
    });
  });
}
