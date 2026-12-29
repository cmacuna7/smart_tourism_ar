import 'package:flutter_test/flutter_test.dart';
import 'package:smart_tourism_ar/core/constants/textos_app.dart';
import 'package:smart_tourism_ar/core/domain/value_objects/tipo_permiso.dart';
import 'package:smart_tourism_ar/core/errors/failure.dart';
import 'package:smart_tourism_ar/features/auth/presentation/viewmodels/mensajes_auth.dart';

void main() {
  String traducir(Failure f, [AccionAuth a = AccionAuth.iniciarSesion]) =>
      mensajeDeFallo(f, a);

  group('mensajeDeFallo', () {
    test('credenciales inválidas usa un mensaje único (RF-01-E05)', () {
      expect(
        traducir(const CredencialesInvalidasFailure()),
        'Correo o contraseña incorrectos',
      );
    });

    test('sin conexión distingue inicio de sesión y registro (RF-01-E06)', () {
      expect(
        traducir(const SinConexionFailure()),
        'Necesitas conexión para iniciar sesión por primera vez',
      );
      expect(
        traducir(const SinConexionFailure(), AccionAuth.registrar),
        kErrorSinConexionRegistro,
      );
    });

    test('correo ya registrado (RF-01-E02)', () {
      expect(
        traducir(const UsuarioYaExisteFailure(), AccionAuth.registrar),
        'Ya existe una cuenta con ese correo',
      );
    });

    test('demasiados intentos y límite de uso comparten mensaje', () {
      expect(
        traducir(const DemasiadosIntentosFailure()),
        kErrorDemasiadosIntentos,
      );
      expect(traducir(const LimiteDeUsoFailure()), kErrorDemasiadosIntentos);
    });

    test('tiempo agotado y validación tienen texto propio', () {
      expect(traducir(const TiempoAgotadoFailure()), kErrorTiempoAgotado);
      expect(
        traducir(const ValidacionFailure({'correo': 'x'})),
        kErrorDatosInvalidos,
      );
    });

    test('cualquier otro fallo da el mensaje genérico, sin detalles', () {
      final otros = <Failure>[
        const DesconocidoFailure(),
        const ServicioNoDisponibleFailure(),
        const AlmacenamientoFailure(),
        const NoAutorizadoFailure(),
        const PermisoDenegadoFailure(TipoPermiso.camara, permanente: false),
      ];
      for (final f in otros) {
        expect(traducir(f), kErrorGenericoAuth, reason: '${f.runtimeType}');
      }
    });
  });
}
