# Smart Tourism AR

Guía turística Android con realidad aumentada e inteligencia artificial: reconoce atractivos turísticos con la cámara y muestra información cultural e histórica (AR y voz). Hecha con Flutter y Dart (Clean Architecture, Riverpod, GoRouter, Material 3).

Estado: Fase 0 (andamiaje). Las reglas, el stack y la arquitectura están en [CLAUDE.md](CLAUDE.md); los requisitos, contratos, plan y decisiones (ADR) en [docs/](docs/).

## Requisitos

- Flutter estable (probado con 3.47.6, Dart 3.13.5)
- JDK 17 y Android SDK

## Comandos

```bash
flutter pub get
dart format --output=none --set-exit-if-changed .
flutter analyze
flutter test
flutter build apk --debug
```

El APK release se firma con `android/key.properties` (no versionado). Sin ese archivo se usa la firma de debug, solo para desarrollo local.
