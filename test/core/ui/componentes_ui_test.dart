import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_tourism_ar/core/constants/textos_app.dart';
import 'package:smart_tourism_ar/core/theme/tema_app.dart';
import 'package:smart_tourism_ar/core/theme/tokens.dart';
import 'package:smart_tourism_ar/core/ui/atoms/avatar_inicial.dart';
import 'package:smart_tourism_ar/core/ui/atoms/boton_principal.dart';
import 'package:smart_tourism_ar/core/ui/molecules/aviso_error.dart';
import 'package:smart_tourism_ar/core/ui/molecules/campo_contrasena.dart';
import 'package:smart_tourism_ar/core/ui/molecules/encabezado_saludo.dart';
import 'package:smart_tourism_ar/core/ui/molecules/estado_vacio.dart';
import 'package:smart_tourism_ar/core/ui/molecules/item_barra.dart';
import 'package:smart_tourism_ar/core/ui/organisms/barra_navegacion_flotante.dart';
import 'package:smart_tourism_ar/core/ui/templates/plantilla_hoja_formulario.dart';

Widget _app(Widget hijo) => MaterialApp(
  theme: TemaApp.claro,
  home: Scaffold(body: Center(child: hijo)),
);

void main() {
  group('BotonPrincipal', () {
    testWidgets('muestra el texto y llama a onPressed', (tester) async {
      var pulsaciones = 0;
      await tester.pumpWidget(
        _app(BotonPrincipal(texto: 'Entrar', onPressed: () => pulsaciones++)),
      );

      await tester.tap(find.text('Entrar'));

      expect(pulsaciones, 1);
    });

    testWidgets('cargando: se deshabilita, muestra progreso y no responde', (
      tester,
    ) async {
      var pulsaciones = 0;
      await tester.pumpWidget(
        _app(
          BotonPrincipal(
            texto: 'Entrar',
            cargando: true,
            onPressed: () => pulsaciones++,
          ),
        ),
      );

      await tester.tap(find.byType(FilledButton), warnIfMissed: false);

      expect(pulsaciones, 0);
      expect(
        tester.widget<FilledButton>(find.byType(FilledButton)).enabled,
        false,
      );
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
    });

    testWidgets('cumple el área táctil mínima y el contraste', (tester) async {
      final semantica = tester.ensureSemantics();
      await tester.pumpWidget(
        _app(BotonPrincipal(texto: 'Entrar', onPressed: () {})),
      );

      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
      await expectLater(tester, meetsGuideline(textContrastGuideline));
      expect(
        tester.getSize(find.byType(FilledButton)).height,
        greaterThanOrEqualTo(kAreaTactilMinima),
      );
      semantica.dispose();
    });
  });

  group('CampoContrasena', () {
    Future<TextEditingController> montar(WidgetTester tester) async {
      final controlador = TextEditingController();
      addTearDown(controlador.dispose);
      await tester.pumpWidget(
        _app(
          CampoContrasena(
            controlador: controlador,
            etiqueta: kEtiquetaContrasena,
            autofillHints: const ['password'],
          ),
        ),
      );
      return controlador;
    }

    bool oculto(WidgetTester tester) =>
        tester.widget<EditableText>(find.byType(EditableText)).obscureText;

    testWidgets('empieza oculta y el botón alterna mostrar/ocultar', (
      tester,
    ) async {
      await montar(tester);
      expect(oculto(tester), isTrue);
      expect(find.byTooltip(kMostrarContrasena), findsOneWidget);

      await tester.tap(find.byTooltip(kMostrarContrasena));
      await tester.pump();

      expect(oculto(tester), isFalse);
      expect(find.byTooltip(kOcultarContrasena), findsOneWidget);
    });

    testWidgets('el botón tiene al menos 48 dp', (tester) async {
      await montar(tester);

      final tamano = tester.getSize(find.byType(IconButton));

      expect(tamano.width, greaterThanOrEqualTo(kAreaTactilMinima));
      expect(tamano.height, greaterThanOrEqualTo(kAreaTactilMinima));
    });

    void esperarSecreto(WidgetTester tester) {
      final campo = tester.widget<EditableText>(find.byType(EditableText));
      expect(campo.enableSuggestions, isFalse);
      expect(campo.autocorrect, isFalse);
      expect(campo.enableIMEPersonalizedLearning, isFalse);
    }

    testWidgets(
      'oculta o visible: sin sugerencias, autocorrección ni aprendizaje',
      (tester) async {
        await montar(tester);
        esperarSecreto(tester);
        expect(
          tester.widget<EditableText>(find.byType(EditableText)).keyboardType,
          TextInputType.text,
        );

        await tester.tap(find.byTooltip(kMostrarContrasena));
        await tester.pump();

        esperarSecreto(tester);
        expect(
          tester.widget<EditableText>(find.byType(EditableText)).keyboardType,
          TextInputType.visiblePassword,
        );
      },
    );

    testWidgets('al deshabilitarse (envío) la contraseña vuelve a ocultarse', (
      tester,
    ) async {
      final controlador = TextEditingController();
      addTearDown(controlador.dispose);
      Widget campo({required bool habilitado}) => _app(
        CampoContrasena(
          controlador: controlador,
          etiqueta: kEtiquetaContrasena,
          autofillHints: const ['password'],
          habilitado: habilitado,
        ),
      );
      await tester.pumpWidget(campo(habilitado: true));
      await tester.tap(find.byTooltip(kMostrarContrasena));
      await tester.pump();
      expect(
        tester.widget<EditableText>(find.byType(EditableText)).obscureText,
        isFalse,
      );

      await tester.pumpWidget(campo(habilitado: false));

      expect(
        tester.widget<EditableText>(find.byType(EditableText)).obscureText,
        isTrue,
      );
    });
  });

  group('AvisoError', () {
    testWidgets('es una región viva con el mensaje', (tester) async {
      final semantica = tester.ensureSemantics();
      await tester.pumpWidget(_app(const AvisoError(mensaje: 'Algo falló')));

      expect(find.text('Algo falló'), findsOneWidget);
      expect(
        tester.getSemantics(find.text('Algo falló')),
        matchesSemantics(label: 'Algo falló', isLiveRegion: true),
      );
      semantica.dispose();
    });
  });

  group('AvatarInicial y EncabezadoSaludo', () {
    test('inicialDe: mayúscula, recorta y tolera vacío', () {
      expect(AvatarInicial.inicialDe('ana'), 'A');
      expect(AvatarInicial.inicialDe('  élan'), 'É');
      expect(AvatarInicial.inicialDe(''), '?');
      expect(AvatarInicial.inicialDe('   '), '?');
    });

    testWidgets('muestra inicial, saludo como encabezado y subtítulo', (
      tester,
    ) async {
      final semantica = tester.ensureSemantics();
      await tester.pumpWidget(
        _app(
          const EncabezadoSaludo(
            saludo: 'Hola, Ana',
            subtitulo: 'Subtítulo',
            nombre: 'Ana',
          ),
        ),
      );

      expect(find.text('A'), findsOneWidget);
      expect(find.text('Subtítulo'), findsOneWidget);
      expect(
        tester.getSemantics(find.text('Hola, Ana')),
        matchesSemantics(label: 'Hola, Ana', isHeader: true),
      );
      semantica.dispose();
    });

    testWidgets('con fuente al 130 % y nombre largo no desborda', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: TemaApp.claro,
          home: MediaQuery(
            data: const MediaQueryData(textScaler: TextScaler.linear(1.3)),
            child: Scaffold(
              body: EncabezadoSaludo(
                saludo: 'Hola, ${'Nombre muy largo ' * 6}',
                subtitulo: 'Subtítulo',
                nombre: 'N',
              ),
            ),
          ),
        ),
      );

      expect(tester.takeException(), isNull);
    });
  });

  group('EstadoVacio', () {
    testWidgets('el titular es un encabezado y el mensaje es visible', (
      tester,
    ) async {
      final semantica = tester.ensureSemantics();
      await tester.pumpWidget(
        _app(
          const EstadoVacio(
            icono: Icons.map,
            titulo: 'Título',
            mensaje: 'Mensaje',
          ),
        ),
      );

      expect(
        tester.getSemantics(find.text('Título')),
        matchesSemantics(label: 'Título', isHeader: true),
      );
      expect(find.text('Mensaje'), findsOneWidget);
      semantica.dispose();
    });
  });

  group('BarraNavegacionFlotante', () {
    const items = [
      DatosItemBarra(icono: Icons.home, etiqueta: 'Inicio'),
      DatosItemBarra(icono: Icons.map, etiqueta: 'Mapa'),
      DatosItemBarra(
        icono: Icons.photo_camera,
        etiqueta: 'Reconocer',
        destacado: true,
      ),
      DatosItemBarra(icono: Icons.favorite, etiqueta: 'Visitas'),
      DatosItemBarra(icono: Icons.person, etiqueta: 'Perfil'),
    ];

    Future<List<int>> montar(
      WidgetTester tester, {
      int seleccionado = 0,
    }) async {
      final pulsados = <int>[];
      await tester.pumpWidget(
        MaterialApp(
          theme: TemaApp.claro,
          home: Scaffold(
            bottomNavigationBar: BarraNavegacionFlotante(
              items: items,
              indiceSeleccionado: seleccionado,
              alSeleccionar: pulsados.add,
            ),
          ),
        ),
      );
      return pulsados;
    }

    testWidgets('informa el índice pulsado', (tester) async {
      final pulsados = await montar(tester);

      await tester.tap(find.bySemanticsLabel('Mapa'));
      await tester.tap(find.bySemanticsLabel('Perfil'));

      expect(pulsados, [1, 4]);
    });

    testWidgets('marca solo el ítem seleccionado en la semántica', (
      tester,
    ) async {
      final semantica = tester.ensureSemantics();
      await montar(tester, seleccionado: 3);

      expect(
        tester.getSemantics(find.bySemanticsLabel('Visitas')),
        matchesSemantics(
          label: 'Visitas',
          isButton: true,
          isSelected: true,
          hasTapAction: true,
          hasFocusAction: true,
          hasSelectedState: true,
          isEnabled: true,
          hasEnabledState: true,
          isFocusable: true,
        ),
      );
      semantica.dispose();
    });

    testWidgets('todos los ítems miden al menos 48 dp', (tester) async {
      final semantica = tester.ensureSemantics();
      await montar(tester);

      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      semantica.dispose();
    });

    testWidgets('con índice -1 ningún ítem queda seleccionado', (tester) async {
      final semantica = tester.ensureSemantics();
      await montar(tester, seleccionado: -1);

      for (final etiqueta in [
        'Inicio',
        'Mapa',
        'Reconocer',
        'Visitas',
        'Perfil',
      ]) {
        expect(
          tester.getSemantics(find.bySemanticsLabel(etiqueta)),
          matchesSemantics(
            label: etiqueta,
            isButton: true,
            hasSelectedState: true,
            hasTapAction: true,
            hasFocusAction: true,
            isEnabled: true,
            hasEnabledState: true,
            isFocusable: true,
          ),
          reason: etiqueta,
        );
      }
      semantica.dispose();
    });
  });

  group('AvisoError sin mensaje', () {
    testWidgets('no ocupa espacio ni expone semántica', (tester) async {
      await tester.pumpWidget(_app(const AvisoError(mensaje: null)));

      expect(tester.getSize(find.byType(AvisoError)), Size.zero);
    });
  });

  group('ItemBarra', () {
    Future<void> montar(
      WidgetTester tester, {
      bool seleccionado = false,
      bool destacado = false,
      VoidCallback? alPulsar,
    }) {
      return tester.pumpWidget(
        _app(
          ItemBarra(
            icono: Icons.home,
            etiqueta: 'Inicio',
            seleccionado: seleccionado,
            destacado: destacado,
            alPulsar: alPulsar ?? () {},
          ),
        ),
      );
    }

    Color? colorFondo(WidgetTester tester) => tester
        .widget<Material>(
          find.descendant(
            of: find.byType(ItemBarra),
            matching: find.byType(Material),
          ),
        )
        .color;

    testWidgets(
      'seleccionado y destacado llevan fondo coral; el resto, transparente',
      (tester) async {
        final esquema = TemaApp.claro.colorScheme;
        await montar(tester, seleccionado: true);
        expect(colorFondo(tester), esquema.primary);
        await montar(tester, destacado: true);
        expect(colorFondo(tester), esquema.primary);
        await montar(tester);
        expect(colorFondo(tester), Colors.transparent);
      },
    );

    testWidgets('el destacado es más grande y ambos cumplen 48 dp', (
      tester,
    ) async {
      await montar(tester);
      final normal = tester.getSize(find.byType(InkResponse));
      await montar(tester, destacado: true);
      final grande = tester.getSize(find.byType(InkResponse));

      expect(normal.width, greaterThanOrEqualTo(kAreaTactilMinima));
      expect(grande.width, kTamanoBotonCentral);
    });

    testWidgets(
      'el fondo lo pinta el Material (no un DecoratedBox que tape la tinta)',
      (tester) async {
        await montar(tester, seleccionado: true);

        expect(
          find.descendant(
            of: find.byType(ItemBarra),
            matching: find.byType(DecoratedBox),
          ),
          findsNothing,
        );
        expect(
          find.descendant(
            of: find.byType(Material),
            matching: find.byType(InkResponse),
          ),
          findsOneWidget,
        );
      },
    );

    testWidgets('pulsar llama a alPulsar', (tester) async {
      var toques = 0;
      await montar(tester, alPulsar: () => toques++);

      await tester.tap(find.byType(ItemBarra));

      expect(toques, 1);
    });
  });

  group('PlantillaHojaFormulario', () {
    testWidgets('muestra cabecera y hoja, con la hoja blanca redondeada', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: TemaApp.claro,
          home: const PlantillaHojaFormulario(
            cabecera: Text('Cabecera'),
            hoja: Text('Hoja'),
          ),
        ),
      );

      expect(find.text('Cabecera'), findsOneWidget);
      expect(find.text('Hoja'), findsOneWidget);
      final decoracion =
          tester
                  .widget<DecoratedBox>(
                    find
                        .ancestor(
                          of: find.text('Hoja'),
                          matching: find.byType(DecoratedBox),
                        )
                        .first,
                  )
                  .decoration
              as BoxDecoration;
      expect(
        decoracion.color,
        TemaApp.claro.colorScheme.surfaceContainerLowest,
      );
      expect(
        decoracion.borderRadius,
        const BorderRadius.vertical(top: Radius.circular(Radios.hoja)),
      );
    });

    testWidgets('la hoja ocupa el resto de la pantalla y se desplaza', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: TemaApp.claro,
          home: PlantillaHojaFormulario(
            cabecera: const Text('Cabecera'),
            hoja: Column(
              children: [for (var i = 0; i < 40; i++) Text('Fila $i')],
            ),
          ),
        ),
      );

      await tester.drag(find.byType(CustomScrollView), const Offset(0, -400));
      await tester.pump();

      expect(tester.takeException(), isNull);
      expect(find.text('Cabecera'), findsNothing);
    });

    testWidgets('con fuente al 130 % no desborda', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: TemaApp.claro,
          home: const MediaQuery(
            data: MediaQueryData(textScaler: TextScaler.linear(1.3)),
            child: PlantillaHojaFormulario(
              cabecera: Text('Cabecera'),
              hoja: Text('Hoja'),
            ),
          ),
        ),
      );

      expect(tester.takeException(), isNull);
    });
  });
}
