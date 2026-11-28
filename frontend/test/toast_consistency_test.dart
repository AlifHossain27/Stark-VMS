import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('all user-facing notifications use AppToast', () {
    final directSnackBars = <String>[];

    for (final entity in Directory('lib').listSync(recursive: true)) {
      if (entity is! File || !entity.path.endsWith('.dart')) continue;

      final normalizedPath = entity.path.replaceAll(r'\', '/');
      if (normalizedPath.endsWith('lib/widgets/app_toast.dart')) continue;

      final source = entity.readAsStringSync();
      if (source.contains('showSnackBar') || source.contains('SnackBar(')) {
        directSnackBars.add(normalizedPath);
      }
    }

    expect(
      directSnackBars,
      isEmpty,
      reason: 'Use AppToast so every notification has the same style and '
          'desktop bottom-right placement.',
    );
  });
}
