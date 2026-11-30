# Contributing to Browser Router

Thank you for considering contributing to **Browser Router**!

## Architecture Guidelines

- **Dependency Inversion**: UI widgets and `AppState` depend on the `RouterGateway` abstraction (`lib/src/core/gateway/router_gateway.dart`), never directly on `MethodChannel`.
- **Open/Closed Principle**:
  - New rule-matching strategies should implement `PatternStrategy` in `lib/src/core/routing/rule_matcher.dart`.
  - New browser brand styles can be registered via `BrowserBrandRegistry.register(...)` in `lib/src/core/theme/browser_brand_registry.dart`.
  - Native routing decisions live in `LinkRouter.kt` (Android) and `LinkRouter.swift` (iOS) so entrypoints stay thin.
- **Modular UI**: Keep feature screens under `lib/src/ui/features/<feature>/` and reusable design-system primitives under `lib/src/ui/widgets/`.

## Local Verification

Before opening a Pull Request, please run:

```bash
flutter pub get
flutter analyze
flutter test
```

If you modify iOS Swift files on macOS, also verify typechecking or Xcode build.
If you modify Android Kotlin files, verify with `flutter build apk --release`.
