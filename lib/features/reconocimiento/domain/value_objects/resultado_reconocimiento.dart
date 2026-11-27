import 'package:smart_tourism_ar/features/atractivos/domain/entities/atractivo_turistico.dart';
import 'package:smart_tourism_ar/features/reconocimiento/domain/entities/reconocimiento.dart';

enum MotivoNoReconocido { claseNinguno, bajoUmbral, margenInsuficiente }

/// "No reconocido" es un resultado de negocio válido, no un `Failure`.
sealed class ResultadoReconocimiento {
  const ResultadoReconocimiento();
}

final class Reconocido extends ResultadoReconocimiento {
  const Reconocido({required this.reconocimiento, required this.atractivo});

  final Reconocimiento reconocimiento;
  final AtractivoTuristico atractivo;
}

final class CandidatoEnCurso extends ResultadoReconocimiento {
  const CandidatoEnCurso({required this.etiqueta, required this.consecutivos});

  final String etiqueta;
  final int consecutivos;
}

final class NoReconocido extends ResultadoReconocimiento {
  const NoReconocido(this.motivo);

  final MotivoNoReconocido motivo;
}
