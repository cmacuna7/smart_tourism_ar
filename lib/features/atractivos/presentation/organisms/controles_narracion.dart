import 'package:flutter/material.dart';
import 'package:smart_tourism_ar/core/constants/textos_app.dart';
import 'package:smart_tourism_ar/core/theme/tokens.dart';
import 'package:smart_tourism_ar/features/atractivos/presentation/adaptadores/narrador_voz.dart';

/// Organismo: controles de la narración (Escuchar, Pausar, Reanudar,
/// Detener), el estado hablado y el aviso. Tonto: recibe el estado y los
/// callbacks. Sin texto para narrar, "Escuchar" queda deshabilitado y la
/// explicación se muestra y se anuncia (RF-05-E04).
class ControlesNarracion extends StatelessWidget {
  const ControlesNarracion({
    required this.fase,
    required this.hayTexto,
    required this.alEscuchar,
    required this.alPausar,
    required this.alReanudar,
    required this.alDetener,
    this.aviso,
    super.key,
  });

  final EstadoNarracion fase;
  final bool hayTexto;

  /// Mensaje ya traducido (voz no disponible, pausa degradada, error).
  final String? aviso;
  final VoidCallback alEscuchar;
  final VoidCallback alPausar;
  final VoidCallback alReanudar;
  final VoidCallback alDetener;

  @override
  Widget build(BuildContext context) {
    final mensaje = hayTexto ? aviso : kNarracionNoDisponible;
    return Semantics(
      container: true,
      label: kEtiquetaControlesNarracion,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: Espaciado.s,
            runSpacing: Espaciado.s,
            children: _botones(),
          ),
          _Estado(fase: fase),
          if (mensaje != null) ...[
            const SizedBox(height: Espaciado.s),
            _Mensaje(texto: mensaje),
          ],
        ],
      ),
    );
  }

  List<Widget> _botones() {
    return switch (fase) {
      EstadoNarracion.narrando => [
        _tonal(Icons.pause, kBotonPausar, alPausar),
        _contorno(Icons.stop, kBotonDetener, alDetener),
      ],
      EstadoNarracion.pausado => [
        _tonal(Icons.play_arrow, kBotonReanudar, alReanudar),
        _contorno(Icons.stop, kBotonDetener, alDetener),
      ],
      _ => [
        _tonal(Icons.volume_up, kBotonEscuchar, hayTexto ? alEscuchar : null),
      ],
    };
  }

  Widget _tonal(IconData icono, String texto, VoidCallback? alPulsar) {
    return FilledButton.tonalIcon(
      onPressed: alPulsar,
      icon: Icon(icono),
      label: Text(texto),
    );
  }

  Widget _contorno(IconData icono, String texto, VoidCallback alPulsar) {
    return OutlinedButton.icon(
      onPressed: alPulsar,
      icon: Icon(icono),
      label: Text(texto),
    );
  }
}

class _Estado extends StatelessWidget {
  const _Estado({required this.fase});

  final EstadoNarracion fase;

  @override
  Widget build(BuildContext context) {
    final texto = switch (fase) {
      EstadoNarracion.narrando => kEstadoNarrando,
      EstadoNarracion.pausado => kEstadoNarracionPausada,
      _ => null,
    };
    if (texto == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: Espaciado.s),
      child: Semantics(
        liveRegion: true,
        child: Text(texto, style: Theme.of(context).textTheme.labelLarge),
      ),
    );
  }
}

class _Mensaje extends StatelessWidget {
  const _Mensaje({required this.texto});

  final String texto;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    return Semantics(
      liveRegion: true,
      container: true,
      child: Text(texto, style: tema.textTheme.bodyMedium),
    );
  }
}
