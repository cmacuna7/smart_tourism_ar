// Hallazgo 10: `desmarcar` no puede quedar por detrás de la marca previa si el
// reloj del dispositivo retrocede (el servidor ordena por fecha).
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_tourism_ar/core/data/bd/fechas_sqlite.dart';
import 'package:smart_tourism_ar/core/data/bd/tablas.dart';

import '../../../fakes/datos_prueba.dart';
import '../../../fakes/entorno_bd.dart';

void main() {
  late EntornoBd entorno;

  setUp(
    () async => entorno = await EntornoBd.crear(
      atractivos: [atractivoPrueba(id: 'atractivo_a')],
    ),
  );
  tearDown(() => entorno.cerrar());

  Future<Map<String, Object?>> filaCola() async =>
      (await entorno.filas(TablaCola.tabla)).single;

  test(
    'con el reloj hacia atrás la baja queda 1 ms después de la marca',
    () async {
      final marca = DateTime.utc(2026, 11, 26, 12);
      await entorno.favoritos.marcar(
        favoritoPrueba(atractivoId: 'atractivo_a', fecha: marca),
      );

      await entorno.favoritos.desmarcar(
        usuarioId: 'u1',
        atractivoId: 'atractivo_a',
        fechaUtc: marca.subtract(const Duration(minutes: 10)),
      );

      final esperada = fechaASql(marca.add(const Duration(milliseconds: 1)));
      final fila = await filaCola();
      expect(fila[TablaCola.operacion], 'eliminar');
      expect(fila[TablaCola.fechaCreacionUtc], esperada);
      expect(
        fila[TablaCola.proximoIntentoUtc],
        fechaASql(marca.subtract(const Duration(minutes: 10))),
        reason: 'la baja puede enviarse ya, aunque el reloj vaya atrasado',
      );
      expect(fila[TablaCola.payload], contains(esperada));
    },
  );

  test('con el reloj en el mismo instante también avanza 1 ms', () async {
    final marca = DateTime.utc(2026, 11, 26, 12);
    await entorno.favoritos.marcar(
      favoritoPrueba(atractivoId: 'atractivo_a', fecha: marca),
    );

    await entorno.favoritos.desmarcar(
      usuarioId: 'u1',
      atractivoId: 'atractivo_a',
      fechaUtc: marca,
    );

    expect(
      (await filaCola())[TablaCola.fechaCreacionUtc],
      fechaASql(marca.add(const Duration(milliseconds: 1))),
    );
  });

  test('con el reloj hacia delante conserva la fecha recibida', () async {
    final marca = DateTime.utc(2026, 11, 26, 12);
    final despues = marca.add(const Duration(minutes: 5));
    await entorno.favoritos.marcar(
      favoritoPrueba(atractivoId: 'atractivo_a', fecha: marca),
    );

    await entorno.favoritos.desmarcar(
      usuarioId: 'u1',
      atractivoId: 'atractivo_a',
      fechaUtc: despues,
    );

    expect((await filaCola())[TablaCola.fechaCreacionUtc], fechaASql(despues));
  });
}
