import 'package:smart_tourism_ar/core/data/firebase/constantes_firebase.dart';
import 'package:smart_tourism_ar/core/data/firebase/escritor_documento_usuario.dart';
import 'package:smart_tourism_ar/features/reconocimiento/data/models/reconocimiento_model.dart';

/// Envío idempotente de reconocimientos a
/// `usuarios/{uid}/reconocimientos/{reconocimientoId}` (id UUID del cliente).
final class ReconocimientoFirestoreDataSource extends EscritorDocumentoUsuario {
  const ReconocimientoFirestoreDataSource(super.firestore)
    : super(
        coleccion: ColeccionesFirestore.reconocimientos,
        convertir: ReconocimientoModel.aDocumento,
      );
}
