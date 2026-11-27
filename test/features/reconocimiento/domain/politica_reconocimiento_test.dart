// TC-020/021/022/027: clase ninguno, umbral, margen y estabilidad (S-08).
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_tourism_ar/features/reconocimiento/domain/services/politica_reconocimiento.dart';
import 'package:smart_tourism_ar/features/reconocimiento/domain/value_objects/configuracion_reconocimiento.dart';
import 'package:smart_tourism_ar/features/reconocimiento/domain/value_objects/prediccion_imagen.dart';
import 'package:smart_tourism_ar/features/reconocimiento/domain/value_objects/resultado_reconocimiento.dart';
import 'package:smart_tourism_ar/features/reconocimiento/domain/value_objects/ventana_estabilidad.dart';

PrediccionImagen _p(
  String etiqueta,
  double confianza, [
  double segunda = 0.05,
]) => PrediccionImagen(
  etiqueta: etiqueta,
  confianza: confianza,
  confianzaSegunda: segunda,
);

void main() {
  const politica = PoliticaReconocimiento();

  test('los valores por defecto son los de S-08', () {
    const c = ConfiguracionReconocimiento();
    expect(c.umbralConfianza, 0.80);
    expect(c.fotogramasEstables, 3);
    expect(c.margenMinimo, 0.15);
    expect(c.etiquetaNinguno, 'ninguno');
  });

  group('descarte', () {
    test('la clase ninguno nunca es candidata aunque tenga alta confianza', () {
      final d = politica.evaluar(
        _p('ninguno', 0.99),
        const VentanaEstabilidad(),
      );
      expect(d.motivoNoReconocido, MotivoNoReconocido.claseNinguno);
      expect(d.confirmada, isFalse);
    });

    test('por debajo del umbral es bajoUmbral', () {
      final d = politica.evaluar(
        _p('basilica', 0.79),
        const VentanaEstabilidad(),
      );
      expect(d.motivoNoReconocido, MotivoNoReconocido.bajoUmbral);
    });

    test('exactamente en el umbral se acepta', () {
      final d = politica.evaluar(
        _p('basilica', 0.80),
        const VentanaEstabilidad(),
      );
      expect(d.motivoNoReconocido, isNull);
    });

    test('con margen insuficiente frente a la segunda clase se descarta', () {
      final d = politica.evaluar(
        _p('basilica', 0.85, 0.75),
        const VentanaEstabilidad(),
      );
      expect(d.motivoNoReconocido, MotivoNoReconocido.margenInsuficiente);
    });

    test('un descarte reinicia la ventana', () {
      final d = politica.evaluar(
        _p('basilica', 0.5),
        const VentanaEstabilidad(etiqueta: 'basilica', consecutivos: 2),
      );
      expect(d.ventana.etiqueta, isNull);
      expect(d.ventana.consecutivos, 0);
    });
  });

  group('estabilidad', () {
    test('el primer fotograma válido abre la ventana con 1', () {
      final d = politica.evaluar(
        _p('basilica', 0.9),
        const VentanaEstabilidad(),
      );
      expect(d.ventana.etiqueta, 'basilica');
      expect(d.ventana.consecutivos, 1);
      expect(d.confirmada, isFalse);
    });

    test('se confirma tras 3 fotogramas consecutivos iguales', () {
      var ventana = const VentanaEstabilidad();
      var confirmada = false;
      for (var i = 0; i < 3; i++) {
        final d = politica.evaluar(_p('basilica', 0.9), ventana);
        ventana = d.ventana;
        confirmada = d.confirmada;
        if (i < 2) expect(confirmada, isFalse);
      }
      expect(confirmada, isTrue);
    });

    test('cambiar de etiqueta reinicia el conteo', () {
      final d = politica.evaluar(
        _p('compania', 0.9),
        const VentanaEstabilidad(etiqueta: 'basilica', consecutivos: 2),
      );
      expect(d.ventana.etiqueta, 'compania');
      expect(d.ventana.consecutivos, 1);
      expect(d.confirmada, isFalse);
    });

    test('respeta una configuración distinta', () {
      const estricta = PoliticaReconocimiento(
        ConfiguracionReconocimiento(
          umbralConfianza: 0.95,
          fotogramasEstables: 1,
        ),
      );
      expect(
        estricta
            .evaluar(_p('b', 0.9), const VentanaEstabilidad())
            .motivoNoReconocido,
        isNotNull,
      );
      expect(
        estricta.evaluar(_p('b', 0.96), const VentanaEstabilidad()).confirmada,
        isTrue,
      );
    });
  });

  test('PrediccionImagen exige coherencia entre confianzas', () {
    expect(
      () => PrediccionImagen(
        etiqueta: 'a',
        confianza: 0.5,
        confianzaSegunda: 0.6,
      ),
      throwsA(isA<AssertionError>()),
    );
    expect(
      () =>
          PrediccionImagen(etiqueta: 'a', confianza: 1.2, confianzaSegunda: 0),
      throwsA(isA<AssertionError>()),
    );
  });

  test('ConfiguracionReconocimiento valida sus rangos', () {
    expect(
      () => ConfiguracionReconocimiento(umbralConfianza: _fuera()),
      throwsA(isA<AssertionError>()),
    );
    expect(
      () => ConfiguracionReconocimiento(fotogramasEstables: _cero()),
      throwsA(isA<AssertionError>()),
    );
  });
}

double _fuera() => 1.5;
int _cero() => 0;
