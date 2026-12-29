import 'package:flutter_test/flutter_test.dart';
import 'package:smart_tourism_ar/app/router/redireccion_sesion.dart';
import 'package:smart_tourism_ar/app/router/rutas.dart';
import 'package:smart_tourism_ar/features/auth/presentation/viewmodels/estado_sesion.dart';

import '../../fakes/datos_prueba.dart';

/// Rutas de la app que exigen sesión (protegidas por defecto).
const List<String> _rutasProtegidas = [
  Rutas.inicioPath,
  Rutas.mapaPath,
  Rutas.visitasPath,
  Rutas.perfilPath,
  Rutas.reconocerPath,
  '/catalogo',
  '/ruta-desconocida',
];

void main() {
  final iniciada = SesionIniciada(usuarioPrueba());

  group('redirigirSegunSesion: cargando', () {
    test('toda ruta espera en /cargando (sin parpadeo de login)', () {
      for (final ruta in [..._rutasProtegidas, Rutas.loginPath]) {
        expect(
          redirigirSegunSesion(const SesionCargando(), ruta),
          Rutas.cargandoPath,
          reason: ruta,
        );
      }
    });

    test('ya en /cargando no redirige (evita bucle)', () {
      expect(
        redirigirSegunSesion(const SesionCargando(), Rutas.cargandoPath),
        isNull,
      );
    });
  });

  group('redirigirSegunSesion: sin sesión (RF-01-E08)', () {
    test('las rutas protegidas redirigen a /login', () {
      for (final ruta in _rutasProtegidas) {
        expect(
          redirigirSegunSesion(const SinSesion(), ruta),
          Rutas.loginPath,
          reason: ruta,
        );
      }
    });

    test('/login y /registro son accesibles', () {
      expect(redirigirSegunSesion(const SinSesion(), Rutas.loginPath), isNull);
      expect(
        redirigirSegunSesion(const SinSesion(), Rutas.registroPath),
        isNull,
      );
    });

    test('salir de /cargando lleva a /login', () {
      expect(
        redirigirSegunSesion(const SinSesion(), Rutas.cargandoPath),
        Rutas.loginPath,
      );
    });
  });

  group('redirigirSegunSesion: con sesión', () {
    test('/login, /registro y /cargando llevan al inicio', () {
      for (final ruta in [
        Rutas.loginPath,
        Rutas.registroPath,
        Rutas.cargandoPath,
      ]) {
        expect(redirigirSegunSesion(iniciada, ruta), Rutas.inicioPath);
      }
    });

    test('las rutas protegidas no se redirigen', () {
      for (final ruta in _rutasProtegidas) {
        expect(redirigirSegunSesion(iniciada, ruta), isNull, reason: ruta);
      }
    });
  });

  test('la lista de rutas públicas solo contiene login y registro', () {
    expect(Rutas.publicas, {Rutas.loginPath, Rutas.registroPath});
  });
}
