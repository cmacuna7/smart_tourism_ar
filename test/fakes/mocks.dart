import 'package:mocktail/mocktail.dart';
import 'package:smart_tourism_ar/core/domain/value_objects/tipo_entidad_sync.dart';
import 'package:smart_tourism_ar/features/atractivos/domain/repositories/atractivo_repository.dart';
import 'package:smart_tourism_ar/features/auth/domain/repositories/auth_repository.dart';
import 'package:smart_tourism_ar/features/favoritos/domain/repositories/favorito_repository.dart';
import 'package:smart_tourism_ar/features/reconocimiento/domain/repositories/reconocimiento_repository.dart';
import 'package:smart_tourism_ar/features/rutas/domain/repositories/ruta_repository.dart';
import 'package:smart_tourism_ar/features/sincronizacion/domain/repositories/sincronizacion_repository.dart';
import 'package:smart_tourism_ar/features/visitas/domain/repositories/visita_repository.dart';

import 'datos_prueba.dart';

class AuthRepositoryMock extends Mock implements AuthRepository {}

class AtractivoRepositoryMock extends Mock implements AtractivoRepository {}

class ReconocimientoRepositoryMock extends Mock
    implements ReconocimientoRepository {}

class RutaRepositoryMock extends Mock implements RutaRepository {}

class VisitaRepositoryMock extends Mock implements VisitaRepository {}

class FavoritoRepositoryMock extends Mock implements FavoritoRepository {}

class SincronizacionRepositoryMock extends Mock
    implements SincronizacionRepository {}

/// Registra los valores de reserva que mocktail necesita para `any()`.
void registrarFallbacks() {
  registerFallbackValue(visitaPrueba());
  registerFallbackValue(favoritoPrueba());
  registerFallbackValue(reconocimientoPrueba());
  registerFallbackValue(atractivoPrueba());
  registerFallbackValue(kAhoraPrueba);
  registerFallbackValue(TipoEntidadSync.visita);
}
