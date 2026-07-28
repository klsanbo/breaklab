import 'package:flutter/widgets.dart';

import '../services/storage/capture_repository.dart';

/// Provides app services to feature screens.
class AppScope extends InheritedWidget {
  const AppScope({
    super.key,
    required super.child,
    required this.captureRepository,
  });

  final CaptureRepository captureRepository;

  static AppScope of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<AppScope>();
    if (scope == null) {
      throw StateError('AppScope was not found above this context.');
    }
    return scope;
  }

  @override
  bool updateShouldNotify(AppScope oldWidget) {
    return captureRepository != oldWidget.captureRepository;
  }
}
