import 'package:smart_tourism_ar/core/data/firebase/constantes_firebase.dart';
import 'package:smart_tourism_ar/core/data/firebase/escritor_documento_usuario.dart';
import 'package:smart_tourism_ar/features/visitas/data/models/visita_model.dart';

/// Envío idempotente de visitas a `usuarios/{uid}/visitas/{visitaId}`
/// (id UUID del cliente).
final class VisitaFirestoreDataSource extends EscritorDocumentoUsuario {
  const VisitaFirestoreDataSource(super.firestore)
    : super(
        coleccion: ColeccionesFirestore.visitas,
        convertir: VisitaModel.aDocumento,
      );
}
