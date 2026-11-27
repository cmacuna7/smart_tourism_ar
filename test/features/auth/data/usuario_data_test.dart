import 'package:flutter_test/flutter_test.dart';
import 'package:smart_tourism_ar/core/data/bd/tablas.dart';
import 'package:smart_tourism_ar/features/auth/data/datasources/local/usuario_local_datasource.dart';
import 'package:smart_tourism_ar/features/auth/data/models/usuario_model.dart';
import 'package:smart_tourism_ar/features/auth/domain/entities/usuario.dart';

import '../../../fakes/datos_prueba.dart';
import '../../../fakes/entorno_bd.dart';

void main() {
  late EntornoBd entorno;
  late UsuarioLocalDataSource local;

  setUp(() async {
    entorno = await EntornoBd.crear();
    local = UsuarioLocalDataSource(entorno.db);
  });

  tearDown(() => entorno.cerrar());

  test('UsuarioModel no guarda el correo y lo recupera de la sesión', () {
    final usuario = usuarioPrueba(rol: RolUsuario.administrador);
    final mapa = UsuarioModel.aMap(usuario);
    expect(mapa.containsKey('correo'), isFalse);
    final vuelta = UsuarioModel.deMap(mapa, correo: 'otro@correo.ec');
    expect(vuelta.correo, 'otro@correo.ec');
    expect(vuelta.rol, RolUsuario.administrador);
    expect(vuelta.fechaCreacionUtc, usuario.fechaCreacionUtc);
  });

  test('guardar un usuario existente actualiza sin borrar sus datos', () async {
    await entorno.visitas.registrar(
      visitaPrueba(),
      ventanaDesdeUtc: kAhoraPrueba,
    );
    await local.guardar(
      Usuario(
        id: 'u1',
        nombre: 'Ana María',
        correo: 'ana@correo.ec',
        rol: RolUsuario.administrador,
        fechaCreacionUtc: DateTime.utc(2030),
      ),
    );

    final fila = (await entorno.filas(TablaUsuario.tabla)).single;
    expect(fila[TablaUsuario.nombre], 'Ana María');
    expect(fila[TablaUsuario.rol], 'administrador');
    // La fecha de creación no cambia y los datos locales sobreviven.
    expect(fila[TablaUsuario.fechaCreacionUtc], '2026-01-02T03:04:05.006Z');
    expect(await entorno.filas(TablaVisita.tabla), hasLength(1));
    expect(await entorno.filas(TablaCola.tabla), hasLength(1));
  });

  test('obtener devuelve el usuario o null', () async {
    final usuario = await local.obtener('u1', correo: 'ana@correo.ec');
    expect(usuario?.nombre, 'Ana');
    expect(await local.obtener('nadie', correo: 'x@y.ec'), isNull);
  });

  test('eliminar borra en cascada todos los datos del usuario', () async {
    await entorno.visitas.registrar(
      visitaPrueba(),
      ventanaDesdeUtc: kAhoraPrueba,
    );
    await entorno.favoritos.marcar(favoritoPrueba());

    await local.eliminar('u1');

    for (final tabla in [
      TablaUsuario.tabla,
      TablaVisita.tabla,
      TablaFavorito.tabla,
      TablaCola.tabla,
    ]) {
      expect(await entorno.filas(tabla), isEmpty, reason: tabla);
    }
    // El catálogo no depende del usuario.
    expect(await entorno.filas(TablaAtractivo.tabla), hasLength(1));
  });

  test('eliminarTodosExcepto conserva solo el usuario actual', () async {
    await local.guardar(usuarioPrueba(id: 'u2'));
    await local.guardar(usuarioPrueba(id: 'u3'));

    await local.eliminarTodosExcepto('u2');

    final ids = (await entorno.filas(TablaUsuario.tabla))
        .map((f) => f[TablaUsuario.id]);
    expect(ids, ['u2']);
  });
}
