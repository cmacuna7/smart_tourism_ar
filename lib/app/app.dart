import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:smart_tourism_ar/app/router/app_router.dart';
import 'package:smart_tourism_ar/core/constants/textos_app.dart';
import 'package:smart_tourism_ar/core/theme/tema_app.dart';

/// Raíz de la aplicación: `MaterialApp.router` con tema Material 3.
class SmartTourismApp extends ConsumerWidget {
  const SmartTourismApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return MaterialApp.router(
      title: kNombreApp,
      theme: TemaApp.claro,
      darkTheme: TemaApp.oscuro,
      routerConfig: ref.watch(routerProvider),
    );
  }
}
