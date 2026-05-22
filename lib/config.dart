import 'package:flutter/foundation.dart';

class AppConfig {
  static const String _definedBaseUrl =
      String.fromEnvironment('API_BASE_URL', defaultValue: '');

  // Priority:
  // 1) --dart-define=API_BASE_URL=...
  // 2) Safe platform defaults for local development.
  static String get apiBaseUrl {
    if (_definedBaseUrl.isNotEmpty) {
      return _definedBaseUrl;
    }

    if (kIsWeb) {
      return 'http://127.0.0.1:5050';
    }

    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
        // Android emulator -> host machine loopback.
        return 'http://10.0.2.2:5050';
      case TargetPlatform.iOS:
      case TargetPlatform.macOS:
      case TargetPlatform.linux:
      case TargetPlatform.windows:
      case TargetPlatform.fuchsia:
        return 'http://127.0.0.1:5050';
    }
  }
}
